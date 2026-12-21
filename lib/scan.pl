use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use File::Path qw(make_path);
use Pox::Util;

my %opt = @ARGV;
my $content = $opt{content};
my $work = $opt{work};
my $out = $opt{out};

my (%dirconf, %dirkeys);
open my $conf, '<:raw', $opt{dirconf} or die "cannot read $opt{dirconf}: $!\n";
while (my $line = <$conf>) {
  chomp $line;
  my ($dir, $key, $value) = split /\t/, $line, 3;
  next unless defined $value;
  $dirconf{$dir}{$key} = $value;
  push @{ $dirkeys{$dir} }, $key;
}
close $conf;

sub parent {
  my ($dir) = @_;
  return $dir =~ m{/} ? $dir =~ s{/[^/]*\z}{}r : '';
}

sub apply_defaults {
  my ($doc) = @_;
  my @levels = ('');
  my $cur = '';
  for my $part (split m{/}, $doc->{dir}) {
    $cur = $cur eq '' ? $part : "$cur/$part";
    push @levels, $cur;
  }
  for my $level (reverse @levels) {
    for my $key (@{ $dirkeys{$level} // [] }) {
      next if $key eq 'group_title' || ($doc->{meta}{$key} // '') ne '';
      $doc->{meta}{$key} = $dirconf{$level}{$key};
      push @{ $doc->{keys} }, $key;
    }
  }
}

sub part {
  my ($s, $offset, $len) = @_;
  return $offset < length $s ? substr $s, $offset, $len : '';
}

sub scan_file {
  my ($path, $id) = @_;
  my $rel = $path =~ s{^\Q$content\E/}{}r;
  my ($file) = $rel =~ m{([^/]*)\z};
  my ($ext) = $file =~ /\.([A-Za-z0-9]+)\z/;
  my %doc = (
    path => $path,
    dir  => parent($rel),
    ext  => $ext // '',
    name => $file =~ s/\.[A-Za-z0-9]+\z//r,
    meta => {},
    keys => [],
  );
  my $meta = $doc{meta};

  open my $fh, '<:raw', $path or die "cannot read $path: $!\n";
  my ($state, $body, $key) = ('start', undef);
  while (my $line = <$fh>) {
    chomp $line;
    $line =~ s/\r\z//;
    if ($state eq 'start') {
      $state = $line =~ /^---[ \t]*\z/ ? 'meta' : 'body';
      next if $state eq 'meta';
    }
    if ($state eq 'meta') {
      if ($line =~ /^(?:---|\.\.\.)[ \t]*\z/) {
        $state = 'body';
      } elsif ($line =~ /^([A-Za-z_][A-Za-z0-9_-]*)[ \t]*:(.*)\z/s) {
        $key = $1;
        my $value = trim($2);
        $value = substr $value, 1, -1 if $value =~ /^(?:".*"|'.*')\z/s;
        $value =~ tr/\t/ /;
        $meta->{$key} = $value;
        push @{ $doc{keys} }, $key;
      } elsif (defined $key && $line =~ /^[ \t]+[^ \t]/) {
        $meta->{$key} .= ' ' . trim($line);
      }
      next;
    }
    next if !defined $body && $line =~ /^[ \t]*\z/;
    $body = defined $body ? "$body\n$line" : $line;
  }
  close $fh;

  apply_defaults(\%doc);
  return undef if $opt{drafts} ne '1' && ($meta->{draft} // '') eq 'true';
  $doc{id} = $id;
  write_file("$work/doc/$id.src", $body // '');

  my $date = $meta->{date} // '';
  $date = $1 if $date eq '' && $doc{name} =~ /^([0-9]{4}-[0-9]{2}-[0-9]{2})/;
  my $base = $doc{name} =~ s/^[0-9]+-[0-9]+-[0-9]+-//r;

  my $url = $meta->{permalink} // '';
  if ($url ne '') {
    my %vars = (name => $doc{name}, slug => $base, year => part($date, 0, 4),
      month => part($date, 5, 2), day => part($date, 8, 2));
    $url =~ s/:$_/$vars{$_}/g for qw(name slug year month day);
  } elsif ($doc{name} eq 'index') {
    $url = $doc{dir} eq '' ? '/' : "/$doc{dir}/";
  } else {
    $url = $doc{dir} eq '' ? "/$doc{name}" : "/$doc{dir}/$doc{name}";
  }

  $doc{date} = $date;
  $doc{url} = $url;
  $doc{layout} = ($meta->{layout} // '') eq '' ? 'page' : $meta->{layout};
  @$meta{qw(url date name)} = ($url, $date, $base);
  push @{ $doc{keys} }, qw(url date name);
  return \%doc;
}

sub sorts_after {
  my ($x, $y) = @_;
  return $x->{name} lt $y->{name} if $x->{date} eq $y->{date};
  return 1 if $x->{date} eq "";
  return 0 if $y->{date} eq "";
  return $x->{date} lt $y->{date};
}

my @files = do {
  open my $list, '<:raw', $opt{files} or die "cannot read $opt{files}: $!\n";
  map { chomp; $_ } <$list>;
};

my @docs;
for my $path (@files) {
  my $doc = scan_file($path, @docs + 1);
  push @docs, $doc if $doc;
}
my %rank = map { $docs[$_] => $_ } 0 .. $#docs;
@docs = sort {
  sorts_after($a, $b) ? 1 : sorts_after($b, $a) ? -1 : $rank{$a} <=> $rank{$b}
} @docs;

open my $data, '>:raw', "$work/content.data" or die;
open my $manifest, '>:raw', "$work/manifest.tsv" or die;
open my $groups, '>:raw', "$work/groups.tsv" or die;
open my $feed, '>:raw', "$work/feed.tsv" or die;

sub emit_doc_data {
  my ($prefix, $doc) = @_;
  print {$data} "$prefix.$_\t" . ($doc->{meta}{$_} // '') . "\n" for @{ $doc->{keys} };
}

sub group_key {
  my ($dir) = @_;
  return $dir eq '' ? 'content' : 'content.' . ($dir =~ tr{/}{.}r);
}

my %group_size;
for my $doc (@docs) {
  next if ($doc->{meta}{list} // '') eq 'false';
  my $dir = $doc->{dir};
  while (1) {
    my $key = group_key($dir);
    my $idx = $group_size{$key}++;
    emit_doc_data("$key.$idx", $doc);
    print {$groups} "$key\t$idx\t$doc->{id}\n";
    last if $dir eq '';
    $dir = parent($dir);
  }
}
print {$data} "$_.length\t$group_size{$_}\n" for sort keys %group_size;
for my $dir (sort keys %dirconf) {
  my $title = $dirconf{$dir}{group_title};
  print {$data} group_key($dir) . ".title\t$title\n" if defined $title;
}

for my $doc (@docs) {
  emit_doc_data("__meta.$doc->{id}", $doc);
  print {$data} "__keys.$doc->{id}\t", join(' ', '', @{ $doc->{keys} }), "\n";
}

my $n = 0;
my $limit = $opt{feed_limit};
for my $doc (@docs) {
  my $rss = $doc->{meta}{rss} // '';
  next if $rss eq '' || $rss eq '0' || $rss eq 'false';
  last if $limit ne '' && $n >= $limit;
  emit_doc_data("feed.$n", $doc);
  print {$feed} "$n\t$doc->{id}\n";
  $n++;
}
print {$data} "feed.length\t$n\n";

$n = 0;
for my $doc (@docs) {
  next if ($doc->{meta}{sitemap} // '') eq 'false';
  my $priority = $doc->{meta}{priority} // '';
  $priority = $doc->{date} ne '' ? '0.7' : '0.5' if $priority eq '';
  print {$data} "sitemap.$n.url\t$doc->{url}\n",
    "sitemap.$n.date\t$doc->{date}\n",
    "sitemap.$n.priority\t$priority\n";
  $n++;
}
print {$data} "sitemap.length\t$n\n";

my %dirs;
for my $doc (@docs) {
  my $url = $doc->{url};
  my ($outfile, $alias) = ('', '');
  if ($url =~ m{/\z}) {
    $outfile = "${out}${url}index.html";
  } elsif ($url =~ /\.[A-Za-z0-9]+\z/) {
    $outfile = "$out$url";
  } else {
    $outfile = "$out$url.html";
    $alias = "$out$url/index.html" if $opt{pretty} ne '0';
  }
  print {$manifest} join("\t", @$doc{qw(id path url layout ext date)}, $outfile, $alias), "\n";
  $dirs{ parent($_) } = 1 for grep { $_ ne '' } $outfile, $alias;
}
close $_ for $data, $manifest, $groups, $feed;
make_path(grep { $_ ne '' } sort keys %dirs);

use strict;
use warnings;
use FindBin;
use lib $FindBin::Bin;
use Pox::Util;
use Pox::Markdown;
use Pox::Template;
use Pox::Minify;

my %opt = @ARGV;
my $work = $opt{work};
our %DATA;
*DATA = \%Pox::Template::DATA;

sub tsv {
  my ($path) = @_;
  open my $fh, '<:raw', $path or die "cannot read $path: $!\n";
  return map { chomp; [split /\t/, $_, -1] } <$fh>;
}

my %layouts;

sub layout {
  my ($name) = @_;
  return $layouts{$name} //= do {
    my ($body, $parent) = (undef, '');
    if (open my $fh, '<:raw', "_layouts/$name.astro") {
      my $state = 'start';
      while (my $line = <$fh>) {
        chomp $line;
        $line =~ s/\r\z//;
        if ($state eq 'start') {
          $state = $line =~ /^---[ \t]*\z/ ? 'meta' : 'body';
          next if $state eq 'meta';
        }
        if ($state eq 'meta') {
          if ($line =~ /^---[ \t]*\z/) {
            $state = 'body';
          } elsif ($line =~ /^([^:]*):(.*)\z/s && trim($1) eq 'layout') {
            $parent = trim($2);
          }
          next;
        }
        $body = defined $body ? "$body\n$line" : $line;
      }
    }
    $body //= '';
    { body => $body, parent => $parent, exists => $body ne '' || $parent ne '' };
  };
}

tpl_load($opt{data});

my $css = '';
for my $file (sort glob 'assets/css/*.css') {
  $css .= read_file($file) . "\n";
}
$css = min_css($css);
$DATA{'site.css'} = $css;
write_file("$opt{out}/assets/css/main.css", "$css\n");

my @manifest = map { +{ id => $_->[0], url => $_->[2], layout => $_->[3], ext => $_->[4],
  date => $_->[5], out => $_->[6], alias => $_->[7] // '' } } tsv($opt{manifest});

my %content;
for my $doc (grep { $_->{ext} eq 'md' || $_->{ext} eq 'markdown' } @manifest) {
  $content{ $doc->{id} } = markdown(tpl_render_document(read_file("$work/doc/$doc->{id}.src")));
}

for (tsv($opt{groups})) {
  my ($group, $idx, $id) = @$_;
  $DATA{"$group.$idx.excerpt"} = md_excerpt($content{$id}, 200) if exists $content{$id};
}
for (tsv($opt{feed})) {
  my ($idx, $id) = @$_;
  $DATA{"feed.$idx.content"} = $content{$id} if exists $content{$id};
}

my @page_keys;
for my $doc (@manifest) {
  my $id = $doc->{id};
  delete @DATA{@page_keys};
  @page_keys = ();
  my $set = sub {
    my ($key, $value) = @_;
    $DATA{"page.$key"} = $value;
    push @page_keys, "page.$key";
  };
  $set->($_, $DATA{"__meta.$id.$_"} // '') for split ' ', $DATA{"__keys.$id"} // '';
  $set->(url => $doc->{url});
  $set->(date => $doc->{date});
  $set->(ogType => $doc->{date} ne '' ? 'article' : 'website');

  my $site_title = $DATA{'site.title'} // '';
  my $title = $DATA{"__meta.$id.title"} // '';
  $set->(seoTitle => $title ne '' && $title ne $site_title ? $title : $site_title);

  my $description = $DATA{"__meta.$id.description"} // '';
  $description = md_excerpt($content{$id}, 200) if $description eq '' && exists $content{$id};
  $description = $DATA{'site.description'} // '' if $description eq '';
  $set->(seoDescription => $description);

  my $body = $content{$id} // tpl_render(read_file("$work/doc/$id.src"));
  my $name = $doc->{layout};
  for (1 .. 16) {
    last if $name eq '' || $name eq 'none';
    my $layout = layout($name);
    last unless $layout->{exists};
    $DATA{__slot} = $body;
    $body = tpl_render($layout->{body});
    $name = $layout->{parent};
  }
  delete $DATA{__slot};

  $body = min_html($body) if $doc->{out} =~ /\.html\z/;
  write_file($doc->{out}, $body);
  write_file($doc->{alias}, $body) if $doc->{alias} ne '';
}
print scalar(@manifest), "\n";

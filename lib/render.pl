use strict;
use warnings;
no warnings "once";
use FindBin;
use lib $FindBin::Bin;
use Pox::Util;

my ($stage, %opt) = @ARGV;
my $file = $opt{file} // '/dev/stdin';

sub slurp {
  open my $fh, '<:raw', $file or die "cannot read $file: $!\n";
  local $/;
  my $text = <$fh> // '';
  $text =~ s/\n\z//;
  return $text;
}

binmode STDOUT, ':raw';

if ($stage eq 'markdown') {
  require Pox::Markdown;
  print Pox::Markdown::markdown(slurp());
} elsif ($stage eq 'highlight') {
  require Pox::Highlight;
  print Pox::Highlight::highlight_block(slurp(), $opt{lang});
} elsif ($stage eq 'template') {
  require Pox::Template;
  Pox::Template::tpl_load($opt{data}) if $opt{data} ne '';
  $Pox::Template::COMPONENTS = $opt{components};
  print $opt{protect}
    ? Pox::Template::tpl_render_document(slurp())
    : Pox::Template::tpl_render(slurp()) . "\n";
} elsif ($stage eq 'minify') {
  require Pox::Minify;
  print $opt{kind} eq 'css'
    ? Pox::Minify::min_css(slurp()) . "\n"
    : Pox::Minify::min_html(slurp()) . "\n";
} elsif ($stage eq "encode") {
  print "$opt{key}\t", enc_encode(slurp()), "\n";
} elsif ($stage eq "frontmatter") {
  open my $fh, '<:raw', $file or die "cannot read $file: $!\n";
  my $state = 'start';
  my $first = 1;
  while (my $line = <$fh>) {
    chomp $line;
    if ($state eq 'start') {
      if ($. == 1 && $line =~ /^---[ \t]*\r?\z/) {
        $state = 'meta';
        next;
      }
      $state = 'body';
    }
    if ($state eq 'meta') {
      if ($line =~ /^(?:---|\.\.\.)[ \t]*\r?\z/) {
        $state = 'body';
        next;
      }
      next unless $opt{mode} eq 'meta';
      $line =~ s/\r\z//;
      if ($line =~ /^([A-Za-z_][A-Za-z0-9_-]*)[ \t]*:(.*)\z/s) {
        my ($key, $value) = ($1, trim($2));
        $value = substr $value, 1, -1 if $value =~ /^".*"\z/s || $value =~ /^'.*'\z/s;
        $value =~ tr/\t/ /;
        print "$key\t$value\n";
      }
      next;
    }
    if ($opt{mode} eq 'body') {
      next if $first && $line =~ /^[ \t]*\r?\z/;
      $first = 0;
      $line =~ s/\r\z//;
      print "$line\n";
    }
  }
} else {
  die "unknown stage: $stage\n";
}

package Pox::Highlight;
use strict;
use warnings;
use Exporter 'import';
use File::Temp qw(tempfile);
use Pox::Util;

our @EXPORT = qw(highlight_block);

my %ALIASES = (
  sh => 'bash', shell => 'bash', zsh => 'bash', js => 'javascript',
  ts => 'typescript', rs => 'rust', py => 'python', yml => 'yaml',
  golang => 'go', md => 'markdown',
);

sub arborium {
  my ($code, $lang) = @_;
  my ($fh, $path) = tempfile(UNLINK => 1);
  binmode $fh, ':raw';
  print {$fh} $code;
  close $fh;
  my $pid = open my $out, '-|' // die "cannot fork: $!\n";
  if (!$pid) {
    open STDERR, '>', '/dev/null';
    exec 'arborium', '--lang', $lang, '--html', $path or exit 127;
  }
  binmode $out, ':raw';
  my $html = do { local $/; <$out> } // '';
  close $out;
  unlink $path;
  die "the arborium CLI is required for syntax highlighting: cargo install arborium-cli\n"
    if $? >> 8 == 127;
  return undef if $?;
  $html =~ s/\n\z//;
  return $html;
}

sub highlight_block {
  my ($code, $lang) = @_;
  return '<pre><code>' . esc_html($code) . '</code></pre>' if $lang eq '';
  my $name = $lang =~ tr/A-Z/a-z/r;
  my $html = arborium($code, $ALIASES{$name} // $name) // esc_html($code);
  return '<pre><code class="language-' . esc_attr($lang) . "\">$html</code></pre>";
}

1;

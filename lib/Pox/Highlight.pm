package Pox::Highlight;
use strict;
use warnings;
use Exporter 'import';
use Digest::SHA qw(sha1_hex);
use File::Path qw(make_path);
use File::Temp qw(tempfile);
use Pox::Util;

our @EXPORT = qw(highlight_block highlighter_id);
our $failures = 0;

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

# Starting arborium for every code block dominates build time, so its output is
# kept in ~/.cache/pox, keyed on the binary, the language and the code.
my $cache = ($ENV{XDG_CACHE_HOME} || ($ENV{HOME} // '.') . '/.cache') . '/pox/highlight';
my $binary;

sub highlighter_id {
  return $binary //= binary_id();
}

sub binary_id {
  my ($path) = grep { -f && -x _ } map { "$_/arborium" } split /:/, $ENV{PATH} // '';
  return '' unless defined $path;
  return join ':', $path, (stat $path)[7, 9];
}

sub cached_arborium {
  my ($code, $lang) = @_;
  my $file = "$cache/" . sha1_hex(join "\0", highlighter_id(), $lang, $code);
  if (open my $fh, '<:raw', $file) {
    local $/;
    return <$fh> // '';
  }
  my $html = arborium($code, $lang);
  if (!defined $html) {
    $failures++;
    return undef;
  }
  # Rename into place so a concurrent build never reads a partial entry.
  eval {
    make_path($cache);
    write_file("$file.$$", $html);
    rename "$file.$$", $file or die "cannot rename $file.$$: $!\n";
  } or warn "highlight cache: $@";
  return $html;
}

sub highlight_block {
  my ($code, $lang) = @_;
  return '<pre><code>' . esc_html($code) . '</code></pre>' if $lang eq '';
  my $name = $lang =~ tr/A-Z/a-z/r;
  my $html = cached_arborium($code, $ALIASES{$name} // $name) // esc_html($code);
  return '<pre><code class="language-' . esc_attr($lang) . "\">$html</code></pre>";
}

1;

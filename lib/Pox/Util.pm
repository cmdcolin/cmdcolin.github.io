package Pox::Util;
use strict;
use warnings;
use Exporter 'import';

our @EXPORT = qw(
  esc_html esc_attr esc_xml trim rtrim indent_width strip_indent slugify
  word_set read_conf frontmatter fence_open fence_closes read_file write_file
);

sub esc_html {
  my ($s) = @_;
  $s =~ s/&/&amp;/g;
  $s =~ s/</&lt;/g;
  $s =~ s/>/&gt;/g;
  return $s;
}

sub esc_attr {
  my $s = esc_html($_[0]);
  $s =~ s/"/&quot;/g;
  return $s;
}

sub esc_xml {
  my $s = esc_attr($_[0]);
  $s =~ s/'/&apos;/g;
  return $s;
}

sub trim {
  my ($s) = @_;
  $s =~ s/^[ \t\r]+//;
  $s =~ s/[ \t\r]+\z//;
  return $s;
}

sub rtrim {
  my ($s) = @_;
  $s =~ s/[ \t\r]+\z//;
  return $s;
}

sub indent_width {
  my ($lead) = $_[0] =~ /^([ \t]*)/;
  return ($lead =~ tr/ //) + 4 * ($lead =~ tr/\t//);
}

sub strip_indent {
  my ($s, $width) = @_;
  my ($w, $i) = (0, 0);
  while ($i < length $s && $w < $width) {
    my $c = substr $s, $i, 1;
    if ($c eq ' ') { $w++ }
    elsif ($c eq "\t") { $w += 4 }
    else { last }
    $i++;
  }
  return substr $s, $i;
}

sub slugify {
  my ($s) = @_;
  $s =~ tr/A-Z/a-z/;
  $s =~ tr/-a-z0-9_ //cd;
  $s =~ tr/ /-/;
  return $s;
}

sub word_set {
  return { map { $_ => 1 } split ' ', $_[0] };
}

# Read key="value" lines from a shell-style conf file as a list of [key, value].
sub read_conf {
  open my $fh, '<', $_[0] or die "cannot read $_[0]: $!\n";
  return map { /^\s*([A-Za-z_]\w*)\s*=\s*"?(.*?)"?\s*$/ ? [$1, $2] : () } <$fh>;
}

# Parse "---" delimited frontmatter. Returns ([[key, value], ...], $body), with
# indented continuation lines folded into the previous value.
sub frontmatter {
  my ($path) = @_;
  my (@pairs, $body);
  open my $fh, '<:raw', $path or return ([], '');
  my $state = 'start';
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
        my ($key, $value) = ($1, trim($2));
        $value = substr $value, 1, -1 if $value =~ /^(?:".*"|'.*')\z/s;
        $value =~ tr/\t/ /;
        push @pairs, [$key, $value];
      } elsif (@pairs && $line =~ /^[ \t]+[^ \t]/) {
        $pairs[-1][1] .= ' ' . trim($line);
      }
      next;
    }
    next if !defined $body && $line =~ /^[ \t]*\z/;
    $body = defined $body ? "$body\n$line" : $line;
  }
  return (\@pairs, $body // '');
}

sub fence_open {
  return $_[0] =~ /^[ \t]{0,3}(`{3,}|~{3,})/ ? $1 : '';
}

sub fence_closes {
  my ($line, $marker) = @_;
  my $c = quotemeta substr $marker, 0, 1;
  my $n = length $marker;
  return $line =~ /^[ \t]{0,3}(?:$c){$n,}[ \t]*\z/ ? 1 : 0;
}

sub read_file {
  my ($path) = @_;
  open my $fh, '<:raw', $path or return '';
  local $/;
  my $text = <$fh> // '';
  close $fh;
  $text =~ s/\n\z//;
  return $text;
}

sub write_file {
  my ($path, $text) = @_;
  open my $fh, '>:raw', $path or die "cannot write $path: $!\n";
  print {$fh} $text;
  close $fh;
}

1;

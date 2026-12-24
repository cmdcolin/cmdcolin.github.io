package Pox::Cache;
use strict;
use warnings;
use Exporter 'import';
use Digest::SHA qw(sha1_hex);
use File::Path qw(make_path);
use Pox::Util;
use Pox::Highlight;

our @EXPORT = qw(cached);

my $dir = '.cache';
my $code;

# Run $make on $input, or reuse the last result if neither the input nor pox
# itself changed. One file per $name, overwritten, so the cache does not grow.
sub cached {
  my ($name, $input, $make) = @_;
  $code //= sha1_hex(join "\0", highlighter_id(), map { read_file($_) } sort glob 'lib/Pox/*.pm');
  my $key = sha1_hex("$code\0$input");
  my $file = "$dir/" . sha1_hex($name);
  if (open my $fh, '<:raw', $file) {
    local $/;
    my $entry = <$fh> // '';
    return substr $entry, 41 if index($entry, "$key\n") == 0;
  }
  my $failures = $Pox::Highlight::failures;
  my $result = $make->($input);
  # Retry failed highlighting next time rather than keeping the plain text.
  return $result if $Pox::Highlight::failures != $failures;
  eval {
    make_path($dir);
    write_file("$file.$$", "$key\n$result");
    rename "$file.$$", $file or die "cannot rename $file.$$: $!\n";
  } or warn "page cache: $@";
  return $result;
}

1;

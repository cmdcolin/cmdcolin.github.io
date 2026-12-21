package Pox::Template;
use strict;
use warnings;
use Exporter 'import';
use Time::Local qw(timegm);
use Pox::Util;

our @EXPORT = qw(render);

# JSX-flavoured templates, compiled to Perl. JS's && || ?: ! "strings" and
# f(x) are already Perl, so an expression only needs its names rewritten:
#   page.title -> $V{page}->{title}   list.map(x => ...) -> list->$map(sub ...)
#   (<b>{x}</b>) -> markup, compiled the same way as the template around it
# {} values are escaped; html(x) passes markup through. <Head /> includes
# _components/Head.html, <slot /> is the wrapped page.
# <style> and <script> bodies are left alone unless the whole body is one {}.
# Avoid apostrophes in markup inside an expression, they read as string quotes.

our %V;
my $STR = qr/"[^"]*"|'[^']*'/;
my $PAREN = qr/(\((?:[^()"']++|$STR|(?-1))*\))/;
my $BRACE = qr/(\{(?:[^{}"']++|$STR|(?-1))*\})/;

sub R { my $s = join '', map { raw($_) // $_ // '' } @_; bless \$s, 'Pox::Raw' }
sub raw { ref $_[0] eq 'Pox::Raw' ? ${ $_[0] } : undef }
sub E { raw($_[0]) // esc_html($_[0] // '') }
sub A { '"' . esc_attr(raw($_[0]) // $_[0] // '') . '"' }

our $map = sub { my ($list, $f) = @_; R(map { E($f->($_)) } @{ $list // [] }) };
our $slice = sub { my ($list, $from, $to) = @_; [grep defined, @{$list}[$from .. $to - 1]] };

my @MONTHS = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my @DAYS = qw(Sun Mon Tue Wed Thu Fri Sat);
sub html { R(@_) }
sub url { $_[0] =~ m{^/} ? $V{site}{baseurl} . $_[0] : $_[0] }
sub absUrl { $_[0] =~ m{^/} ? $V{site}{url} . url($_[0]) : $_[0] }
sub dateIso { "$_[0]T00:00:00+00:00" }
sub dateRfc822 {
  my ($y, $m, $d) = split /-/, $_[0];
  my $wday = (gmtime timegm(0, 0, 0, $d, $m - 1, $y))[6];
  return "$DAYS[$wday], $d $MONTHS[$m - 1] $y 00:00:00 +0000";
}

# A JS expression as Perl source.
sub js {
  (my $s = shift) =~ s{
      (?<str>$STR)
    | \(\s*(?<markup><(?:[^()]++|$PAREN)*)\)
    | (?<arg>\w+)\s*=>(?<body>(?:[^()"']++|$STR|$PAREN)*)
    | \.(?<method>\w+)\(
    | \.(?<field>\w+)
    | (?<func>[A-Za-z_]\w*\()
    | (?<var>[A-Za-z_]\w*)
  }{
    my %m = %+;
    $m{str} // $m{func}
      // (defined $m{markup} ? compile($m{markup})
      : defined $m{arg} ? "sub { local \$V{$m{arg}} = shift; " . js($m{body}) . ' }'
      : defined $m{method} ? "->\$$m{method}("
      : defined $m{field} ? "->{$m{field}}"
      : "\$V{$m{var}}")
  }gex;
  return $s;
}

# A template as Perl source for its markup.
sub compile {
  (my $t = shift) =~ s{(=?)$BRACE|<slot\s*/>|<([A-Z]\w*)\s*/>|(<(?:style|script)\b[^>]*>(?!\{).*?</(?:style|script)>|[^\{<=]+|.)}{
    defined $4 ? "'" . $4 =~ s/([\\'])/\\$1/gr . "',"
    : defined $3 ? compile(read_file("_components/$3.html")) . ','
    : defined $2 ? ($1 ? "'=', A(" : 'E(') . js(substr $2, 1, -1) . '),'
    : '$V{slot},'
  }gse;
  return "R($t)";
}

my %compiled;
sub render {
  my ($text, $ctx) = @_;
  my $f = $compiled{$text} //= eval('sub { ' . compile($text) . ' }') || die $@;
  local %V = %$ctx;
  return ${ $f->() };
}

1;

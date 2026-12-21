package Pox::Template;
use strict;
use warnings;
use Exporter 'import';
use Time::Local qw(timegm);
use Pox::Util;

our @EXPORT = qw(render);

# JSX-flavoured templates over nested Perl data:
#   {page.title}   {url("/about")}   href={absUrl(page.url)}
#   {cond && (<b>x</b>)}   {cond ? (<b>x</b>) : (<i>y</i>)}
#   {list.slice(0, 8).map(item => (<li>{item.title}</li>))}
#   <Head />  (a partial from _components/)    <slot />  (the wrapped page)
# {} values are escaped; html(x) passes markup through. Avoid apostrophes in
# markup inside an expression, they read as string quotes.

my @MONTHS = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my @DAYS = qw(Sun Mon Tue Wed Thu Fri Sat);

my %FUNCS = (
  url => sub { $_[0] =~ m{^/} ? $_[1]{site}{baseurl} . $_[0] : $_[0] },
  absUrl => sub { $_[0] =~ m{^/} ? $_[1]{site}{url} . $_[1]{site}{baseurl} . $_[0] : $_[0] },
  dateIso => sub { "$_[0]T00:00:00+00:00" },
  dateRfc822 => sub {
    my ($y, $m, $d) = split /-/, $_[0];
    my $wday = (gmtime timegm(0, 0, 0, $d, $m - 1, $y))[6];
    return "$DAYS[$wday], $d $MONTHS[$m - 1] $y 00:00:00 +0000";
  },
);

# Index of the bracket closing the one at $i, or -1.
sub match_close {
  my ($s, $i) = @_;
  my $depth = 0;
  for (; $i < length $s; $i++) {
    my $c = substr $s, $i, 1;
    if ($c eq '"' || $c eq "'") {
      my $end = index $s, $c, $i + 1;
      return -1 if $end < 0;
      $i = $end;
    } elsif ($c =~ /[({\[]/) {
      $depth++;
    } elsif ($c =~ /[)}\]]/) {
      return $i if --$depth == 0;
    }
  }
  return -1;
}

# Split at the first top-level $op, or return nothing.
sub split_top {
  my ($s, $op) = @_;
  for (my $i = 0; $i < length $s; $i++) {
    my $c = substr $s, $i, 1;
    if ($c eq '"' || $c eq "'") {
      $i = index $s, $c, $i + 1;
      return if $i < 0;
    } elsif ($c =~ /[({\[]/) {
      $i = match_close($s, $i);
      return if $i < 0;
    } elsif (substr($s, $i, length $op) eq $op) {
      return (substr($s, 0, $i), substr($s, $i + length $op));
    }
  }
  return;
}

sub truthy { defined $_[0] && $_[0] ne '' && $_[0] ne 'false' && $_[0] ne '0' }

sub lookup {
  my ($path, $ctx) = @_;
  my $v = $ctx;
  for my $key (split /\./, $path) {
    $v = ref $v eq 'HASH' ? $v->{$key} : ref $v eq 'ARRAY' ? $v->[$key] : undef;
  }
  return $v;
}

# Evaluate an expression; returns ($value, $is_markup).
sub expr {
  my ($s, $ctx) = @_;
  $s =~ s/^\s+|\s+\z//g;
  if (my ($cond, $rest) = split_top($s, '?')) {
    my ($yes, $no) = split_top($rest, ':');
    return expr(truthy((expr($cond, $ctx))[0]) ? $yes : $no, $ctx);
  }
  if (my ($left, $right) = split_top($s, '&&')) {
    return truthy((expr($left, $ctx))[0]) ? expr($right, $ctx) : '';
  }
  if (my ($left, $right) = split_top($s, '||')) {
    my @v = expr($left, $ctx);
    return truthy($v[0]) ? @v : expr($right, $ctx);
  }
  return truthy((expr($1, $ctx))[0]) ? '' : 'true' if $s =~ /^!(.*)\z/s;
  if ($s =~ /^\(/ && match_close($s, 0) == length($s) - 1) {
    my $inner = substr $s, 1, -1;
    return $inner =~ /^\s*</ ? (render($inner, $ctx), 1) : expr($inner, $ctx);
  }
  return $2 if $s =~ /^(['"])(.*)\1\z/s;
  if ($s =~ /^([\w.]+?)(?:\.slice\(0,\s*(\d+)\))?\.map\(\s*(\w+)\s*=>\s*(.*)\)\z/s) {
    my ($list, $limit, $var, $body) = ($1, $2, $3, $4);
    my @items = @{ lookup($list, $ctx) // [] };
    splice @items, $limit if defined $limit && $limit < @items;
    return join('', map { my ($v, $markup) = expr($body, { %$ctx, $var => $_ });
      $markup ? $v : esc_html($v) } @items), 1;
  }
  if ($s =~ /^(\w+)\((.*)\)\z/s) {
    my ($name, $args) = ($1, $2);
    my ($arg) = expr($args, $ctx);
    return $arg, 1 if $name eq 'html';
    return $FUNCS{$name}->($arg, $ctx);
  }
  return lookup($s, $ctx) // '';
}

sub render {
  my ($text, $ctx) = @_;
  my $out = '';
  pos($text) = 0;
  while (pos($text) < length $text) {
    if ($text =~ /\G([^{<]+)/gc) {
      $out .= $1;
    } elsif ($text =~ m{\G<slot\s*/>}gc) {
      $out .= $ctx->{slot} // '';
    } elsif ($text =~ m{\G<([A-Z]\w*)\s*/>}gc) {
      $out .= render(read_file("_components/$1.html"), $ctx);
    } elsif ($text =~ /\G\{/gc) {
      my $start = pos($text) - 1;
      my $end = match_close($text, $start);
      if ($end < 0) {
        $out .= '{';
        next;
      }
      my ($v, $markup) = expr(substr($text, $start + 1, $end - $start - 1), $ctx);
      my $attr = $out =~ /=\z/;
      $out .= $attr ? '"' . esc_attr($v) . '"' : $markup ? $v : esc_html($v);
      pos($text) = $end + 1;
    } else {
      $text =~ /\G(.)/gcs;
      $out .= $1;
    }
  }
  return $out;
}

1;

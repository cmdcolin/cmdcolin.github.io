package Pox::Template;
use strict;
use warnings;
use Exporter 'import';
use Time::Local qw(timegm);
use Pox::Util;

our @EXPORT = qw(render);

# A tiny template language:
#   {{ path | filter }}   escaped value      {{{ path }}}   raw value
#   {{#if path}}..{{else}}..{{/if}}
#   {{#each list as item limit=N}}..{{/each}}
#   {{> Name }}           include _components/Name.html
# A path is dotted ("page.title") or a quoted string ('/archive').

my @MONTHS = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my @DAYS = qw(Sun Mon Tue Wed Thu Fri Sat);

my %FILTERS = (
  url => sub { $_[0] =~ m{^/} ? $_[1]{site}{baseurl} . $_[0] : $_[0] },
  abs => sub { $_[0] =~ m{^/} ? $_[1]{site}{url} . $_[1]{site}{baseurl} . $_[0] : $_[0] },
  iso => sub { "$_[0]T00:00:00+00:00" },
  rfc822 => sub {
    my ($y, $m, $d) = split /-/, $_[0];
    my $wday = (gmtime timegm(0, 0, 0, $d, $m - 1, $y))[6];
    return "$DAYS[$wday], $d $MONTHS[$m - 1] $y 00:00:00 +0000";
  },
);

sub lookup {
  my ($path, $ctx) = @_;
  return $1 if $path =~ /^'(.*)'\z/;
  my $v = $ctx;
  for my $key (split /\./, $path) {
    $v = ref $v eq 'HASH' ? $v->{$key} : ref $v eq 'ARRAY' ? $v->[$key] : undef;
  }
  return $v;
}

sub value {
  my ($expr, $ctx) = @_;
  my ($path, @filters) = split /\s*\|\s*/, $expr;
  my $v = lookup($path, $ctx) // '';
  $v = $FILTERS{$_}->($v, $ctx) for @filters;
  return $v;
}

sub truthy { defined $_[0] && $_[0] ne '' && $_[0] ne 'false' && $_[0] ne '0' }

sub each_item {
  my ($list, $var, $limit, $body, $ctx) = @_;
  my @items = @{ lookup($list, $ctx) // [] };
  splice @items, $limit if defined $limit && $limit < @items;
  return join '', map { render($body, { %$ctx, $var => $_ }) } @items;
}

sub render {
  my ($text, $ctx) = @_;
  $text =~ s{
      \{\{\{\s*(.*?)\s*\}\}\}
    | \{\{\#each\s+(\S+)\s+as\s+(\w+)(?:\s+limit=(\d+))?\s*\}\}(.*?)\{\{/each\}\}
    | \{\{\#if\s+(.+?)\s*\}\}(.*?)(?:\{\{else\}\}(.*?))?\{\{/if\}\}
    | \{\{>\s*(\w+)\s*\}\}
    | \{\{\s*(.*?)\s*\}\}
  }{
      defined $1 ? value($1, $ctx)
    : defined $2 ? each_item($2, $3, $4, $5, $ctx)
    : defined $6 ? render(truthy(value($6, $ctx)) ? $7 : $8 // '', $ctx)
    : defined $9 ? render(read_file("_components/$9.html"), $ctx)
    : esc_attr(value($10, $ctx))
  }gsex;
  return $text;
}

1;

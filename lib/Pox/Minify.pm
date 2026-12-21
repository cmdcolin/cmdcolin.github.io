package Pox::Minify;
use strict;
use warnings;
use Exporter 'import';
use Pox::Util;

our @EXPORT = qw(min_css min_html);

my $BLOCK = word_set(
  'html head body div p ul ol li table thead tbody tfoot tr td th section article'
  . ' aside nav header footer main h1 h2 h3 h4 h5 h6 hr form fieldset blockquote'
  . ' figure figcaption dl dt dd pre meta link title style script noscript address'
  . ' details summary video audio source track'
);
my $RAW = word_set('pre textarea script style');

sub min_css {
  my ($css) = @_;
  $css =~ tr/\r//d;
  my $out = '';
  pos($css) = 0;
  while (pos($css) < length $css) {
    if ($css =~ m{\G/\*}gc) {
      $css =~ m{\G.*?\*/}sgc or last;
    } elsif ($css =~ /\G("(?:\\.|[^"\\])*(?:"|\\?\z)|'(?:\\.|[^'\\])*(?:'|\\?\z))/sgc) {
      $out .= $1;
    } elsif ($css =~ /\G[ \t\n]+/gc) {
      next if pos($css) >= length $css;
      my $next = substr $css, pos($css), 1;
      $out .= ' ' if $out ne '' && $out !~ /[{}:;,>~+]\z/ && index('{}:;,>~+)', $next) < 0;
    } elsif ($css =~ /\G([{};:,>])/gc) {
      my $c = $1;
      $out =~ s/ \z//;
      $out =~ s/;\z// if $c eq "}";
      $out .= $c;
    } elsif ($css =~ m{\G([^/"' \t\n{};:,>]+|.)}sgc) {
      $out .= $1;
    }
  }
  $out =~ s/^ +//;
  $out =~ s/ +\z//;
  return $out;
}

sub tag_name {
  my ($name) = $_[0] =~ m{^</?([^ \t\n>/]*)};
  return $name =~ tr/A-Z/a-z/r;
}

sub min_html {
  my ($html) = @_;
  my ($out, $prevtag) = ('', '');
  pos($html) = 0;
  while (pos($html) < length $html) {
    if ($html =~ /\G(?=<!--)/gc) {
      $html =~ /\G.*?-->/sgc or last;
    } elsif ($html =~ /\G(<[^>]*>)/gc) {
      my $tag = $1;
      $out .= $tag;
      $prevtag = tag_name($tag);
      next if $tag =~ m{^</} || !$RAW->{$prevtag};
      my $start = pos $html;
      my $end = index substr($html, $start) =~ tr/A-Z/a-z/r, "</$prevtag";
      next if $end < 0;
      $out .= substr $html, $start, $end;
      pos($html) = $start + $end;
    } elsif ($html =~ /\G</gc) {
      $out .= substr $html, pos($html) - 1;
      last;
    } elsif ($html =~ /\G[ \t\n\r]+/gc) {
      next if $out eq '' || pos($html) >= length $html;
      my $next = $html =~ /\G(?!<!--)(?=<)/ ? tag_name(substr $html, pos $html) : '';
      if ($out =~ />\z/) {
        next if $next ne '' && ($BLOCK->{$next} || $BLOCK->{$prevtag});
        next if $next eq '' && $BLOCK->{$prevtag};
      }
      $out .= ' ' unless $out =~ / \z/;
    } elsif ($html =~ /\G([^< \t\n\r]+)/gc) {
      $out .= $1;
    }
  }
  return $out;
}

1;

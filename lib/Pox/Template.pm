package Pox::Template;
use strict;
use warnings;
use Exporter 'import';
use POSIX ();
use Pox::Util;
use Pox::Markdown qw(md_find_run md_strip_tags);

our @EXPORT = qw(tpl_load tpl_render tpl_render_document);

our %DATA;
our $COMPONENTS = '_components';

our (%ALIAS, %LOCAL, @MASK);
our ($X, $P) = ('', 0);
our ($RAW, $LAST_RAW, $DEPTH) = (0, 0, 0);
our ($SETHTML, $HAS_SETHTML) = ('', 0);

my %component_cache;

my @MONTHS = qw(January February March April May June July August September
  October November December);
my @MONTH_ABBRS = qw(Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec);
my @DAYS = qw(Sat Sun Mon Tue Wed Thu Fri);

sub tpl_load {
  my ($file) = @_;
  open my $fh, '<:raw', $file or return;
  while (my $line = <$fh>) {
    chomp $line;
    my $tab = index $line, "\t";
    $DATA{ substr $line, 0, $tab } = enc_decode(substr $line, $tab + 1) if $tab >= 0;
  }
  close $fh;
}

sub sstr {
  my ($s, $i, $len) = @_;
  if ($i < 0) {
    $len += $i;
    $i = 0;
  }
  return '' if $len <= 0 || $i >= length $s;
  return substr $s, $i, $len;
}

sub awk_num {
  my ($s) = @_;
  return $1 + 0
    if $s =~ /^[ \t\n\r\f\x0b]*([-+]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][-+]?[0-9]+)?)/;
  return ($1 eq '-' ? -1 : 1) * 9**9**9 if $s =~ /^[ \t\n\r\f\x0b]*([-+])inf/i;
  return 0;
}

sub awk_str {
  my ($n) = @_;
  return $n > 0 ? '+inf' : '-inf' if $n == 9**9**9 || $n == -9**9**9;
  return '0' if $n == 0;
  return sprintf '%.0f', $n if $n == int $n;
  return sprintf '%.6g', $n;
}

sub nth {
  my ($list, $n) = @_;
  return '' unless $n >= 1 && $n <= @$list && $n == int $n;
  return $list->[$n - 1];
}

sub day_abbr {
  my ($y, $m, $d) = map { awk_num($_) } date_parts($_[0]);
  if ($m < 3) {
    $m += 12;
    $y -= 1;
  }
  my $k = POSIX::fmod($y, 100);
  my $j = int($y / 100);
  my $t = POSIX::fmod($d + int(13 * ($m + 1) / 5) + $k + int($k / 4) + int($j / 4) + 5 * $j, 7);
  return nth(\@DAYS, $t + 1);
}

sub date_parts {
  my @p = split /-/, $_[0], -1;
  return map { $_ // '' } @p[0 .. 2];
}

my %CALLS = (
  url => sub {
    my ($v) = @_;
    return substr($v, 0, 1) eq '/' ? ($DATA{'site.baseurl'} // '') . $v : $v;
  },
  absUrl => sub {
    my ($v) = @_;
    return substr($v, 0, 1) eq '/'
      ? ($DATA{'site.url'} // '') . ($DATA{'site.baseurl'} // '') . $v
      : $v;
  },
  upper => sub { (my $v = $_[0]) =~ tr/a-z/A-Z/; $v },
  lower => sub { (my $v = $_[0]) =~ tr/A-Z/a-z/; $v },
  stripHtml => sub { md_strip_tags($_[0]) },
  dateLong => sub {
    my ($y, $m, $d) = date_parts($_[0]);
    return nth(\@MONTHS, awk_num($m)) . ' ' . awk_str(awk_num($d)) . ", $y";
  },
  dateRfc822 => sub {
    my ($y, $m, $d) = date_parts($_[0]);
    return day_abbr($_[0]) . ", $d " . nth(\@MONTH_ABBRS, awk_num($m)) . " $y 00:00:00 +0000";
  },
  dateIso => sub { "$_[0]T00:00:00+00:00" },
  xml => sub { esc_xml($_[0]) },
  default => sub { $_[0] eq '' ? $_[1] // '' : $_[0] },
  join => sub { $_[0] . ($_[1] // '') },
);

sub tpl_call {
  my ($name, @argv) = @_;
  $argv[0] //= '';
  my $fn = $CALLS{$name};
  return $fn ? $fn->(@argv) : $argv[0];
}

sub tpl_resolve {
  my ($name) = @_;
  for (1 .. 16) {
    my ($head, $rest) = $name =~ /^([^.]*)(.*)\z/s;
    return $name unless exists $ALIAS{$head};
    $name = $ALIAS{$head} . $rest;
  }
  return $name;
}

sub tpl_get {
  my ($name) = @_;
  return $LOCAL{$name} if exists $LOCAL{$name};
  my $key = tpl_resolve($name);
  return $LOCAL{$key} if exists $LOCAL{$key};
  return $DATA{$key} // '';
}

sub truthy {
  my ($v) = @_;
  return $v ne '' && $v ne 'false' && $v ne '0';
}

sub skip_string {
  my ($s, $i) = @_;
  my $q = substr $s, $i, 1;
  pos($s) = $i + 1;
  if ($q eq '"') {
    $s =~ /\G[^"\\]*+(?:\\.?[^"\\]*+)*+/gcs;
  } else {
    $s =~ /\G[^'\\]*+(?:\\.?[^'\\]*+)*+/gcs;
  }
  return pos $s;
}

sub match_brace {
  my ($s, $from) = @_;
  my $depth = 0;
  pos($s) = $from;
  while ($s =~ /\G[^"'{}]*+(.)/gs) {
    if ($1 eq '{') {
      $depth++;
    } elsif ($1 eq '}') {
      return pos($s) - 1 if --$depth == 0;
    } else {
      my $end = skip_string($s, pos($s) - 1);
      return -1 if $end >= length $s;
      pos($s) = $end + 1;
    }
  }
  return -1;
}

sub ws {
  return if $P >= length $X;
  pos($X) = $P;
  $X =~ /\G[ \t\n]*/gc;
  $P = pos $X;
}

sub at {
  my ($tok) = @_;
  ws();
  return sstr($X, $P, length $tok) eq $tok;
}

sub take {
  my ($tok) = @_;
  return 0 unless at($tok);
  $P += length $tok;
  return 1;
}

sub scan_word {
  my ($class) = @_;
  my $start = $P;
  if ($P < length $X) {
    pos($X) = $P;
    $X =~ /\G$class*/gc;
    $P = pos $X;
  }
  return sstr($X, $start, $P - $start);
}

sub string_literal {
  my $q = substr $X, $P++, 1;
  my $out = '';
  my $n = length $X;
  while ($P < $n) {
    my $c = substr $X, $P, 1;
    if ($c eq '\\') {
      $out .= sstr($X, $P + 1, 1);
      $P += 2;
      next;
    }
    $P++;
    last if $c eq $q;
    $out .= $c;
  }
  return $out;
}

sub template_literal {
  my $n = length $X;
  my $out = '';
  $P++;
  while ($P < $n) {
    my $c = substr $X, $P, 1;
    if ($c eq '\\') {
      $out .= sstr($X, $P + 1, 1);
      $P += 2;
    } elsif ($c eq '`') {
      $P++;
      last;
    } elsif (substr($X, $P, 2) eq '${') {
      $P++;
      my $j = match_brace($X, $P);
      $j = $n - 1 if $j < 0;
      $out .= tpl_eval(sstr($X, $P + 1, $j - $P - 1));
      $P = $j + 1;
    } else {
      $out .= $c;
      $P++;
    }
  }
  return $out;
}

sub skip_balanced {
  my ($i, $open, $close) = @_;
  my $n = length $X;
  my $depth = 0;
  while ($i < $n) {
    my $c = substr $X, $i, 1;
    if ($c eq '"' || $c eq "'") {
      $i = skip_string($X, $i);
    } elsif ($c eq $open) {
      $depth++;
    } elsif ($c eq $close) {
      return $i if --$depth == 0;
    }
    $i++;
  }
  return -1;
}

sub jsx_end {
  my ($i) = @_;
  my $n = length $X;
  my $depth = 0;
  while (($i = index $X, '<', $i) >= 0) {
    my $closing = sstr($X, $i + 1, 1) eq '/';
    my $j = skip_balanced($i, '<', '>');
    return $n - 1 if $j < 0;
    if ($closing) {
      $depth--;
    } elsif (substr($X, $j - 1, 1) ne '/') {
      $depth++;
    }
    return $j if $depth <= 0;
    $i = $j + 1;
  }
  return $n - 1;
}

sub scan_operand {
  my ($stop_at_branch) = @_;
  my $n = length $X;
  my $start = $P;
  my $depth = 0;
  while ($P < $n) {
    my $c = substr $X, $P, 1;
    if ($c eq '"' || $c eq "'") {
      $P = skip_string($X, $P);
    } elsif ($c eq '(' || $c eq '[') {
      $depth++;
    } elsif ($c eq ')' || $c eq ']') {
      last if $depth == 0;
      $depth--;
    } elsif ($depth == 0) {
      if ($stop_at_branch) {
        last if $c eq ':' || $c eq '?';
        my $two = substr $X, $P, 2;
        last if $two eq '&&' || $two eq '||';
      } else {
        last if $c eq ',';
      }
    }
    $P++;
  }
  return sstr($X, $start, $P - $start);
}

sub grab {
  ws();
  my $c = sstr($X, $P, 1);
  if ($c eq '(') {
    my $j = skip_balanced($P, '(', ')');
    if ($j < 0) {
      $P = 0;
      return ('', 0);
    }
    my $text = substr $X, $P + 1, $j - $P - 1;
    $P = $j + 1;
    return ($text, substr(trim($text), 0, 1) eq '<');
  }
  if ($c eq '<') {
    my $j = jsx_end($P);
    my $text = substr $X, $P, $j - $P + 1;
    $P = $j + 1;
    return ($text, 1);
  }
  return (scan_operand(1), 0);
}

sub branch_value {
  my ($text, $markup) = @_;
  return tpl_eval($text) unless $markup;
  my $out = tpl_render($text);
  $RAW = 1;
  return $out;
}

sub map_list {
  my ($list, $ident, $body, $markup) = @_;
  my $count = awk_num(tpl_get("$list.length"));
  my $out = '';
  if ($count > 0) {
    local $ALIAS{$ident};
    for (my $i = 0; $i < $count; $i++) {
      $ALIAS{$ident} = "$list.$i";
      $LOCAL{index} = $i;
      $LOCAL{first} = $i == 0 ? 'true' : '';
      $LOCAL{last} = $i == $count - 1 ? 'true' : '';
      $out .= $markup ? tpl_render($body) : tpl_eval($body);
    }
  }
  $RAW = 1;
  return $out;
}

sub call {
  my ($path) = @_;
  $P++;
  if ($path =~ /\.map\z/) {
    my $list = tpl_resolve(substr $path, 0, -4);
    ws();
    my $ident = scan_word('[A-Za-z0-9_]');
    take('=>');
    my ($body, $markup) = grab();
    take(')');
    return map_list($list, $ident, $body, $markup);
  }
  my @argv;
  while ($P < length $X) {
    ws();
    if (sstr($X, $P, 1) eq ')') {
      $P++;
      last;
    }
    my $before = $P;
    ws();
    push @argv, tpl_eval(scan_operand(0));
    ws();
    $P++ if sstr($X, $P, 1) eq ',';
    last if $P == $before;
  }
  return tpl_call($path, @argv);
}

sub primary {
  ws();
  my $c = sstr($X, $P, 1);
  return template_literal() if $c eq '`';
  return string_literal() if $c eq '"' || $c eq "'";
  if ($c eq '(' || $c eq '<') {
    my ($body, $markup) = grab();
    return branch_value($body, $c eq '<' || $markup);
  }
  return scan_word('[0-9.]') if $c =~ /^[0-9]\z/;
  my $path = scan_word('[A-Za-z0-9_.:]');
  if ($path eq '') {
    $P++;
    return '';
  }
  return sstr($X, $P, 1) eq '(' ? call($path) : tpl_get($path);
}

sub unary {
  return truthy(unary()) ? '' : 'true' if take('!');
  return primary();
}

sub concat {
  my $v = unary();
  while (at('+')) {
    $P++;
    $v .= unary();
  }
  return $v;
}

sub compare {
  my $v = concat();
  return concat() eq $v ? 'true' : '' if take('==');
  return concat() ne $v ? 'true' : '' if take('!=');
  return awk_num($v) < awk_num(concat()) ? q(true) : q() if take(q(<));
  return $v;
}

sub expr {
  my $v = compare();
  ws();
  if (take('&&')) {
    my ($text, $markup) = grab();
    return truthy($v) ? branch_value($text, $markup) : '';
  }
  if (take('||')) {
    my ($text, $markup) = grab();
    return truthy($v) ? $v : branch_value($text, $markup);
  }
  if (take('?')) {
    my ($text, $markup) = grab();
    take(':');
    my ($other, $other_markup) = grab();
    return truthy($v) ? branch_value($text, $markup) : branch_value($other, $other_markup);
  }
  return $v;
}

sub tpl_eval {
  my ($source) = @_;
  local ($X, $P, $RAW) = ($source, 0, 0);
  my $value = expr();
  $LAST_RAW = $RAW;
  return $value;
}

sub component_path {
  my ($name) = @_;
  for my $ext ('astro', 'html') {
    my $path = "$COMPONENTS/$name.$ext";
    return $path if -f $path && -r _;
  }
  return '';
}

sub parse_component {
  my ($path) = @_;
  my (@meta, @body);
  open my $fh, '<:raw', $path or return { meta => [], body => '' };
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
      } elsif ((my $colon = index $line, ':') >= 0) {
        my $value = trim(substr $line, $colon + 1);
        $value = substr $value, 1, -1 if $value =~ /^(["']).*\1\z/s;
        push @meta, [trim(substr $line, 0, $colon), $value];
      }
      next;
    }
    push @body, $line;
  }
  close $fh;
  return { meta => \@meta, body => join "\n", @body };
}

sub read_component {
  my ($path, $prefix) = @_;
  my $component = $component_cache{$path} //= parse_component($path);
  $DATA{"$prefix.$_->[0]"} = $_->[1] for @{ $component->{meta} };
  return $component->{body};
}

sub tag_end {
  my ($s, $from) = @_;
  pos($s) = $from;
  while ($s =~ /\G[^"'{>]*+(.)/gs) {
    return pos($s) - 1 if $1 eq '>';
    my $end = $1 eq '{' ? match_brace($s, pos($s) - 1) : index $s, $1, pos $s;
    return -1 if $end < 0;
    pos($s) = $end + 1;
  }
  return -1;
}

sub attrs {
  my ($s, $prefix, $as_props) = @_;
  my $n = length $s;
  my $out = '';
  ($SETHTML, $HAS_SETHTML) = ('', 0);
  pos($s) = 0;
  while ($s =~ /\G[^A-Za-z_:]*([A-Za-z_:][A-Za-z0-9_:.-]*)[ \t\n]*/gc) {
    my $key = $1;
    if ($s !~ /\G=[ \t\n]*/gc) {
      if ($as_props) {
        $DATA{"$prefix.$key"} = 'true';
      } else {
        $out .= " $key";
      }
      next;
    }
    my ($value, $raw) = ('', 0);
    my $i = pos $s;
    my $c = sstr($s, $i, 1);
    if ($c eq '"' || $c eq "'") {
      my $end = index $s, $c, $i + 1;
      $end = $n if $end < 0;
      $value = substr $s, $i + 1, $end - $i - 1;
      pos($s) = $end < $n ? $end + 1 : $n;
    } elsif ($c eq '{') {
      my $end = match_brace($s, $i);
      $end = $n if $end < 0;
      $value = tpl_eval(sstr($s, $i + 1, $end - $i - 1));
      $raw = $LAST_RAW;
      pos($s) = $end < $n ? $end + 1 : $n;
    } else {
      $s =~ /\G([^ \t\n]*)/gc;
      $value = $1;
    }
    if ($key eq 'set:html') {
      ($SETHTML, $HAS_SETHTML) = ($value, 1);
    } elsif ($as_props) {
      $DATA{"$prefix.$key"} = $value;
    } else {
      $out .= qq( $key=") . ($raw ? $value : esc_attr($value)) . '"';
    }
  }
  return $out;
}

sub find_close_tag {
  my ($s, $i, $name) = @_;
  my $len = length $name;
  my $depth = 1;
  while (($i = index $s, '<', $i) >= 0) {
    if (substr($s, $i + 1, $len + 1) eq "/$name" && sstr($s, $i + $len + 2, 1) =~ /^[ \t\n>]\z/) {
      return $i if --$depth == 0;
    } elsif (substr($s, $i + 1, $len) eq $name && sstr($s, $i + $len + 1, 1) =~ m{^[ \t\n>/]\z}) {
      my $j = tag_end($s, $i + 1);
      $depth++ if $j >= 0 && substr($s, $j - 1, 1) ne '/';
    }
    $i++;
  }
  return -1;
}

sub past_close_tag {
  my ($s, $endtag) = @_;
  my $gt = index $s, '>', $endtag;
  return $gt >= 0 ? $gt + 1 : $endtag;
}

sub component {
  my ($name, $attrs, $children) = @_;
  my $path = component_path($name);
  return '' if $path eq '';
  local $DEPTH = $DEPTH + 1;
  my $prefix = "__props.$DEPTH";
  my $body = read_component($path, $prefix);
  attrs($attrs, $prefix, 1);
  local $ALIAS{props} = $prefix;
  local $LOCAL{__slot} = $children;
  return tpl_render($body);
}

sub tpl_render {
  my ($text) = @_;
  my $n = length $text;
  my $out = '';
  my $i = 0;
  while ($i < $n) {
    pos($text) = $i;
    if ($text =~ /\G([^{<]+)/gc) {
      $out .= $1;
      $i = pos $text;
      next;
    }

    if (substr($text, $i, 1) eq '{') {
      my $j = match_brace($text, $i);
      if ($j < 0) {
        $out .= '{';
        $i++;
        next;
      }
      my $value = tpl_eval(substr $text, $i + 1, $j - $i - 1);
      $out .= $LAST_RAW ? $value : esc_html($value);
      $i = $j + 1;
      next;
    }

    if (substr($text, $i, 2) eq '<>') {
      $i += 2;
      next;
    }
    if (substr($text, $i, 3) eq '</>') {
      $i += 3;
      next;
    }

    my $tagend = sstr($text, $i + 1, 1) =~ m{^[A-Za-z/]\z} ? tag_end($text, $i) : -1;
    pos($text) = $i;
    if ($tagend < 0 || $text !~ m{\G<(/?[A-Za-z][A-Za-z0-9_:.-]*)}gc) {
      $out .= '<';
      $i++;
      next;
    }
    my $name = $1;
    if (substr($name, 0, 1) eq '/') {
      $out .= substr $text, $i, $tagend - $i + 1;
      $i = $tagend + 1;
      next;
    }
    my $selfclosing = substr($text, $tagend - 1, 1) eq '/';
    my $attrs = sstr($text, $i + 1 + length $name,
      $tagend - $i - 1 - length($name) - ($selfclosing ? 1 : 0));

    if ($name eq 'slot') {
      $out .= exists $LOCAL{__slot} ? $LOCAL{__slot} : tpl_get('__slot');
      my $end = $selfclosing ? -1 : find_close_tag($text, $tagend + 1, 'slot');
      $i = $end >= 0 ? past_close_tag($text, $end) : $tagend + 1;
      next;
    }

    if ($name =~ /^[A-Z]/ && component_path($name) ne '') {
      my $end = $selfclosing ? -1 : find_close_tag($text, $tagend + 1, $name);
      if ($end >= 0) {
        my $children = tpl_render(substr $text, $tagend + 1, $end - $tagend - 1);
        $out .= component($name, $attrs, $children);
        $i = past_close_tag($text, $end);
      } else {
        $out .= component($name, $attrs, '');
        $i = $tagend + 1;
      }
      next;
    }

    if ($name eq 'Fragment') {
      attrs($attrs, '', 0);
      $out .= $SETHTML if $HAS_SETHTML;
      my $end = $selfclosing ? -1 : find_close_tag($text, $tagend + 1, 'Fragment');
      if ($end >= 0) {
        $out .= tpl_render(substr $text, $tagend + 1, $end - $tagend - 1) unless $HAS_SETHTML;
        $i = past_close_tag($text, $end);
      } else {
        $i = $tagend + 1;
      }
      next;
    }

    $out .= "<$name" . attrs($attrs, '', 0) . ($selfclosing ? ' />' : '>');
    $i = $tagend + 1;
    if ($HAS_SETHTML) {
      $out .= $SETHTML;
      my $end = $selfclosing ? -1 : find_close_tag($text, $i, $name);
      if ($end >= 0) {
        $i = past_close_tag($text, $end);
        $out .= "</$name>";
      }
    }
  }
  return $out;
}

sub mask {
  push @MASK, $_[0];
  return "\x03" . @MASK . "\x03";
}

sub mask_fences {
  my ($text) = @_;
  my ($out, $marker, $block) = ('', '');
  for my $line (split /\n/, $text, -1) {
    if (defined $block) {
      $block .= "\n$line";
      if (fence_closes($line, $marker)) {
        $out .= mask($block) . "\n";
        undef $block;
      }
      next;
    }
    $marker = fence_open($line);
    if ($marker ne '') {
      $block = $line;
    } else {
      $out .= "$line\n";
    }
  }
  $out .= "$block\n" if defined $block;
  return $out;
}

sub mask_code {
  my ($text) = @_;
  my $n = length $text;
  my $out = '';
  my $i = 0;
  while ($i < $n) {
    pos($text) = $i;
    if ($text =~ /\G([^`]+)/gc) {
      $out .= $1;
      $i = pos $text;
      next;
    }
    $text =~ /\G(`+)/gc;
    my $run = length $1;
    my $j = md_find_run($text, $i + $run + 1, $run) - 1;
    if ($j >= 0) {
      $out .= mask(substr $text, $i, $j + $run - $i);
      $i = $j + $run;
    } else {
      $out .= '`';
      $i++;
    }
  }
  return $out;
}

sub unmask {
  my ($text) = @_;
  $text =~ s/\x03([0-9]*)\x03?/masked($1)/ge;
  return $text;
}

sub masked {
  my $n = $_[0] eq '' ? 0 : $_[0] + 0;
  return $n >= 1 && $n <= @MASK ? $MASK[$n - 1] : '';
}

sub tpl_render_document {
  my ($text) = @_;
  @MASK = ();
  return unmask(tpl_render(mask_code(mask_fences($text))));
}

1;

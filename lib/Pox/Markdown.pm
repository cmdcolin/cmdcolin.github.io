package Pox::Markdown;
use strict;
use warnings;
use Exporter 'import';
use Pox::Util;
use Pox::Highlight;

our @EXPORT = qw(markdown md_excerpt md_find_run md_strip_tags);

my %BLOCK_TAGS = %{ word_set(
  'address article aside blockquote center details dialog dir div dl dd dt'
  . ' fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6'
  . ' head header hr html iframe legend li link main menu nav noframes ol'
  . ' optgroup option p param pre script section source style summary table'
  . ' tbody td tfoot th thead title tr track ul video audio canvas svg'
) };

my $ITEM = qr/(?:[-*+]|[0-9]+[.)])/;

my (%slugs, %ref_url, %ref_title);

sub markdown {
  my ($text) = @_;
  %slugs = %ref_url = %ref_title = ();
  return render(collect_refs($text), 0);
}

sub md_excerpt {
  my ($html, $limit) = @_;
  my $text = $html;
  my $p = index $text, '<p>';
  if ($p >= 0) {
    $text = substr $text, $p + 3;
    my $end = index $text, '</p>';
    $text = substr $text, 0, $end if $end >= 0;
  }
  $text = md_strip_tags($text);
  $text =~ tr/\n/ /;
  $text =~ s/  +/ /g;
  $text = trim($text);
  if ($limit > 0 && length $text > $limit) {
    $text = substr $text, 0, $limit;
    $text =~ s/[^ ]*\z//;
    $text = trim($text) . '...';
  }
  return $text;
}

sub md_find_run {
  my ($s, $from, $len) = @_;
  return find_run($s, $from - 1, $len) + 1;
}

sub md_strip_tags {
  my ($s) = @_;
  my ($out, $depth) = ('', 0);
  for my $piece (split /([<>])/, $s) {
    if ($piece eq '<') { $depth++ }
    elsif ($piece eq '>') { $depth-- if $depth }
    elsif (!$depth) { $out .= $piece }
  }
  $out =~ s/&lt;/</g;
  $out =~ s/&gt;/>/g;
  $out =~ s/&quot;/"/g;
  $out =~ s/&amp;/&/g;
  return $out;
}

sub find_run {
  my ($s, $from, $len) = @_;
  pos($s) = $from;
  while ($s =~ /\G[^`]*(`+)/g) {
    return $-[1] if length $1 == $len;
  }
  return -1;
}

sub slug {
  my $base = slugify($_[0]);
  $base = 'section' if $base eq '';
  my ($id, $n) = ($base, 0);
  $id = $base . '-' . ++$n while $slugs{$id};
  $slugs{$id} = 1;
  return $id;
}

sub heading {
  my ($level, $inner) = @_;
  my $id = slug(md_strip_tags($inner));
  return qq(<h$level id="$id"><a href="#$id" style="margin-right: 10px">#</a>$inner</h$level>);
}

sub match_bracket {
  my ($s, $start, $open, $close) = @_;
  my $depth = 0;
  for (my $i = $start; $i < length $s; $i++) {
    my $c = substr $s, $i, 1;
    if ($c eq '\\') { $i++ }
    elsif ($c eq $open) { $depth++ }
    elsif ($c eq $close) { return $i if --$depth == 0 }
  }
  return -1;
}

sub split_dest {
  my $s = trim($_[0]);
  my ($url, $title) = ($s, '');
  my $j = substr($s, 0, 1) eq '<' ? index($s, '>') : index($s, ' ');
  if ($j >= 0) {
    my $lead = substr($s, 0, 1) eq '<' ? 1 : 0;
    $url = substr $s, $lead, $j - $lead;
    $s = trim(substr $s, $j + 1);
  } else {
    $s = '';
  }
  if ($s =~ /^(["'(])/) {
    my $q = $1 eq '(' ? ')' : $1;
    my $end = index $s, $q, 1;
    $title = substr $s, 1, $end - 1 if $end > 0;
  }
  return ($url, $title);
}

sub link_html {
  my ($text, $url, $title) = @_;
  my $out = '<a href="' . esc_attr($url) . '"';
  $out .= ' title="' . esc_attr($title) . '"' if $title ne '';
  return $out . '>' . md_inline($text) . '</a>';
}

sub image_html {
  my ($alt, $url, $title) = @_;
  my $out = '<img src="' . esc_attr($url) . '" alt="' . esc_attr(md_strip_tags(md_inline($alt))) . '"';
  $out .= ' title="' . esc_attr($title) . '"' if $title ne '';
  return $out . '>';
}

sub ref_label {
  my $label = trim($_[0]);
  $label =~ tr/A-Z/a-z/;
  return $label;
}

sub emph_close {
  my ($s, $from, $delim) = @_;
  my $dl = length $delim;
  my $n = length $s;
  for (my $i = $from; $i < $n; $i++) {
    my $c = substr $s, $i, 1;
    if ($c eq '\\') {
      $i++;
      next;
    }
    next if substr($s, $i, $dl) ne $delim;
    if ($dl == 1 && substr($s, $i + 1, 1) eq $delim) {
      $i++;
      next;
    }
    next if substr($s, $i - 1, 1) =~ /[ \t]/;
    return $i;
  }
  return -1;
}

sub md_inline {
  my ($s) = @_;
  my $out = '';
  my $n = length $s;
  my $i = 0;
  while ($i < $n) {
    pos($s) = $i;
    if ($s =~ /\G([^\002\\`!\[<h*_~&>]+)/g) {
      $out .= $1;
      $i = pos $s;
      next;
    }
    my $c = substr $s, $i, 1;
    my $c2 = substr $s, $i, 2;

    if ($c eq "\002") {
      $out .= '<br>';
      $i++;
      next;
    }

    if ($c eq '\\' && $i < $n - 1 && index(q(\\`*_{}[]()#+-.!<>~|"'), substr($s, $i + 1, 1)) >= 0) {
      $out .= esc_html(substr $s, $i + 1, 1);
      $i += 2;
      next;
    }

    if ($c eq '`') {
      pos($s) = $i;
      $s =~ /\G(`+)/g;
      my $run = length $1;
      my $j = find_run($s, $i + $run, $run);
      if ($j >= 0) {
        my $inner = substr $s, $i + $run, $j - $i - $run;
        $inner = substr $inner, 1, -1 if $inner =~ /^ .* \z/s && trim($inner) ne '';
        $inner =~ tr/\n/ /;
        $out .= '<code>' . esc_html($inner) . '</code>';
        $i = $j + $run;
        next;
      }
    }

    if ($c2 eq '![' || $c eq '[') {
      my $image = $c2 eq '![';
      my $open = $image ? $i + 1 : $i;
      my $j = match_bracket($s, $open, '[', ']');
      if ($j >= 0) {
        my $inner = substr $s, $open + 1, $j - $open - 1;
        my $emit = sub {
          my ($url, $title, $next) = @_;
          $out .= $image ? image_html($inner, $url, $title) : link_html($inner, $url, $title);
          $i = $next;
        };
        my $after = substr $s, $j + 1, 1;
        my $k = $after eq '(' ? match_bracket($s, $j + 1, '(', ')')
          : $after eq '[' ? match_bracket($s, $j + 1, '[', ']') : -1;
        if ($k >= 0 && $after eq '(') {
          $emit->(split_dest(substr $s, $j + 2, $k - $j - 2), $k + 1);
          next;
        }
        if ($k >= 0) {
          my $label = ref_label(substr $s, $j + 2, $k - $j - 2);
          $label = ref_label($inner) if $label eq '';
          if (exists $ref_url{$label}) {
            $emit->($ref_url{$label}, $ref_title{$label}, $k + 1);
            next;
          }
        }
        my $label = ref_label($inner);
        if (exists $ref_url{$label}) {
          $emit->($ref_url{$label}, $ref_title{$label}, $j + 1);
          next;
        }
      }
    }

    if ($c eq '<') {
      pos($s) = $i;
      if ($s =~ /\G<([a-zA-Z][a-zA-Z0-9+.-]*:[^ \t<>]*)>/gc) {
        $out .= '<a href="' . esc_attr($1) . '">' . esc_html($1) . '</a>';
      } elsif ($s =~ /\G<([^ \t<>@]+@[^ \t<>@]+\.[^ \t<>@]+)>/gc) {
        $out .= '<a href="mailto:' . esc_attr($1) . '">' . esc_html($1) . '</a>';
      } elsif ($s =~ /\G(<\/?[a-zA-Z][a-zA-Z0-9-]*(?:[ \t]+[^<>]*)?\/?>|<!--.*-->)/gcs) {
        $out .= $1;
      } else {
        $out .= '&lt;';
        $i++;
        next;
      }
      $i = pos $s;
      next;
    }

    if ($c eq 'h') {
      pos($s) = $i;
      if ($s =~ /\G(https?:\/\/[^ \t\n<>]*)/g) {
        (my $url = $1) =~ s/[.,;:!?)\]}'"]+\z//;
        $out .= '<a href="' . esc_attr($url) . '">' . esc_html($url) . '</a>';
        $i += length $url;
        next;
      }
    }

    if ($c2 eq '**' || $c2 eq '__' || $c2 eq '~~') {
      my $j = emph_close($s, $i + 2, $c2);
      if ($j >= 0) {
        my $tag = $c2 eq '~~' ? 'del' : 'strong';
        $out .= "<$tag>" . md_inline(substr $s, $i + 2, $j - $i - 2) . "</$tag>";
        $i = $j + 2;
        next;
      }
    }

    if (($c eq '*' || $c eq '_') && substr($s, $i + 1, 1) =~ /[^ \t]/
        && ($c eq '*' || $i == 0 || substr($s, $i - 1, 1) !~ /[A-Za-z0-9]/)) {
      my $j = emph_close($s, $i + 1, $c);
      if ($j >= 0 && ($c eq '*' || substr($s, $j + 1, 1) !~ /[A-Za-z0-9]/)) {
        $out .= '<em>' . md_inline(substr $s, $i + 1, $j - $i - 1) . '</em>';
        $i = $j + 1;
        next;
      }
    }

    if ($c eq '&') {
      pos($s) = $i;
      if ($s =~ /\G(&(?:#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]*);)/g) {
        $out .= $1;
        $i = pos $s;
      } else {
        $out .= '&amp;';
        $i++;
      }
      next;
    }

    $out .= $c eq '>' ? '&gt;' : $c;
    $i++;
  }
  return $out;
}

sub blank { $_[0] =~ /^[ \t]*\z/ }

sub is_item { $_[0] =~ /^[ \t]*$ITEM(?:[ \t]|\z)/ }

sub item_ordered { $_[0] =~ /^[ \t]*[0-9]+[.)]/ ? 1 : 0 }

sub is_heading { $_[0] =~ /^[ \t]{0,3}#{1,6}(?:[ \t]|\z)/ }

sub is_quote { $_[0] =~ /^[ \t]{0,3}>/ }

sub is_html_block {
  my ($line) = @_;
  return 1 if $line =~ /^[ \t]{0,3}<[!?]/;
  return 0 unless $line =~ /^[ \t]{0,3}<\/?([a-zA-Z][a-zA-Z0-9-]*)/;
  (my $tag = $1) =~ tr/A-Z/a-z/;
  return $BLOCK_TAGS{$tag} ? 1 : 0;
}

sub is_table_delim {
  my ($line) = @_;
  return $line =~ /^[ \t]*\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*\z/;
}

sub split_row {
  my $s = trim($_[0]);
  $s =~ s/^\|//;
  $s =~ s/\|\z//;
  return map { trim($_) } split /\|/, $s, -1;
}

sub align_of {
  my $s = trim($_[0] // '');
  return $s =~ /^:.*:\z/s ? 'center' : $s =~ /^:/ ? 'left' : $s =~ /:\z/ ? 'right' : '';
}

sub cell {
  my ($tag, $text, $align) = @_;
  my $attr = $align ne '' ? qq( align="$align") : '';
  return "<$tag$attr>" . md_inline($text) . "</$tag>";
}

sub paragraph_text {
  my ($s) = @_;
  $s =~ s/[ \t][ \t]+\n/\002\n/g;
  $s =~ s/\\\n/\002\n/g;
  $s =~ s/[ \t]+\n/\n/g;
  return $s;
}

sub render {
  my ($text, $tight) = @_;
  my @L = split /\n/, $text, -1;
  my $N = @L;
  my @blocks;
  my $i = 0;
  while ($i < $N) {
    my $line = $L[$i];

    if (blank($line)) {
      $i++;
      next;
    }

    my $fence = fence_open($line);
    if ($fence ne '') {
      (my $lang = $line) =~ s/^[ \t]*//;
      $lang = substr $lang, length $fence;
      $lang =~ s/^[ \t]*//;
      $lang =~ s/[ \t].*\z//s;
      my $j = $i + 1;
      $j++ while $j < $N && !fence_closes($L[$j], $fence);
      push @blocks, highlight_block(join("\n", @L[$i + 1 .. $j - 1]), $lang);
      $i = $j + 1;
      next;
    }

    if ($line =~ /^[ \t]{0,3}(#{1,6})(?:[ \t]|\z)(.*)\z/s) {
      my ($level, $htext) = (length $1, trim($2));
      $htext =~ s/[ \t]+#+[ \t]*\z//;
      push @blocks, heading($level, md_inline($htext));
      $i++;
      next;
    }

    if ($line =~ /^[ \t]{0,3}(?:(?:\*[ \t]*){3,}|(?:-[ \t]*){3,}|(?:_[ \t]*){3,})\z/) {
      push @blocks, '<hr>';
      $i++;
      next;
    }

    if (is_quote($line)) {
      my @quoted;
      while ($i < $N && !blank($L[$i])) {
        (my $inner = $L[$i++]) =~ s/^[ \t]{0,3}>[ ]?//;
        push @quoted, $inner;
      }
      push @blocks, "<blockquote>\n" . render(join("\n", @quoted), 0) . "\n</blockquote>";
      next;
    }

    if (indent_width($line) >= 4) {
      my @code;
      my $j = $i;
      while ($j < $N) {
        my $k = $j;
        $k++ while $k < $N && blank($L[$k]);
        last if $k >= $N || indent_width($L[$k]) < 4;
        push @code, ('') x ($k - $j), strip_indent($L[$k], 4);
        $j = $k + 1;
      }
      push @blocks, highlight_block(join("\n", @code), '');
      $i = $j;
      next;
    }

    if (is_html_block($line)) {
      my $j = $i;
      $j++ while $j < $N && !blank($L[$j]);
      push @blocks, join "\n", @L[$i .. $j - 1];
      $i = $j;
      next;
    }

    if ($i < $N - 1 && index($line, '|') >= 0 && $L[$i + 1] =~ /-/ && is_table_delim($L[$i + 1])) {
      my @head = split_row($line);
      my @aligns = map { align_of($_) } split_row($L[$i + 1]);
      my $table = "<table>\n<thead>\n<tr>\n";
      $table .= cell('th', $head[$_], $aligns[$_] // '') . "\n" for 0 .. $#head;
      $table .= "</tr>\n</thead>\n";
      my $body = '';
      my $j = $i + 2;
      while ($j < $N && index($L[$j], '|') >= 0 && !blank($L[$j])) {
        my @cells = split_row($L[$j++]);
        $body .= "<tr>\n";
        $body .= cell('td', $cells[$_] // '', $aligns[$_] // '') . "\n" for 0 .. $#head;
        $body .= "</tr>\n";
      }
      $table .= "<tbody>\n$body</tbody>\n" if $body ne '';
      push @blocks, "$table</table>";
      $i = $j;
      next;
    }

    if (is_item($line)) {
      push @blocks, render_list(\@L, \$i);
      next;
    }

    my $buf = '';
    my $j = $i;
    while ($j < $N) {
      my $l = $L[$j];
      last if blank($l);
      if ($j > $i) {
        last if is_item($l) || fence_open($l) ne '' || is_heading($l) || is_quote($l);
        if ($l =~ /^[ \t]{0,3}(?:(=+)|-+)[ \t]*\z/) {
          push @blocks, heading(defined $1 ? 1 : 2, md_inline(paragraph_text($buf)));
          $buf = '';
          $j++;
          last;
        }
        $buf .= "\n";
      }
      $buf .= rtrim($l);
      if ($l =~ /[ \t][ \t]+\z/ || $l =~ /\\\z/) {
        $buf = rtrim($buf);
        $buf =~ s/\\\z//;
        $buf .= "\002";
      }
      $j++;
    }
    if ($buf ne '') {
      my $inner = md_inline(paragraph_text($buf));
      push @blocks, $tight ? $inner : "<p>$inner</p>";
    }
    $i = $j;
  }
  return join "\n", grep { $_ ne '' } @blocks;
}

sub render_list {
  my ($L, $ip) = @_;
  my $i = $$ip;
  my $N = @$L;
  my $line = $L->[$i];
  my $indent = indent_width($line);
  my $ordered = item_ordered($line);
  my $loose = 0;

  my $j = $i;
  while ($j < $N) {
    my $l = $L->[$j];
    if (blank($l)) {
      my $k = $j;
      $k++ while $k < $N && blank($L->[$k]);
      last unless $k < $N && (indent_width($L->[$k]) > $indent
        || (is_item($L->[$k]) && indent_width($L->[$k]) <= $indent + 3
          && item_ordered($L->[$k]) == $ordered));
      $loose = 1;
      $j = $k;
      next;
    }
    if (is_item($l) && indent_width($l) <= $indent + 3) {
      last if item_ordered($l) != $ordered && $j > $i;
    } elsif (indent_width($l) <= $indent && $j == $i) {
      last;
    }
    $j++;
  }
  $$ip = $j;

  my @items;
  my $cont = 0;
  for my $l (@$L[$i .. $j - 1]) {
    my $w = indent_width($l);
    if (is_item($l) && $w <= $indent + 3 && (!@items || $w < $cont)) {
      $l =~ /^[ \t]*($ITEM[ \t]*)(.*)\z/s;
      push @items, $2;
      $cont = $w + length $1;
    } elsif (@items) {
      $items[-1] .= "\n" . strip_indent($l, $cont);
    }
  }

  my $tag = $ordered ? 'ol' : 'ul';
  my $attr = '';
  if ($ordered) {
    my ($start) = $line =~ /^[ \t]*([0-9]+)/;
    $start = sprintf '%.0f', $start;
    $attr = qq( start="$start") if $start != 1;
  }
  my $buf = '';
  my $tasks = 0;
  for my $text (@items) {
    my $li = '<li>';
    my $inner;
    if ($text =~ /^\[([ xX])\][ \t][ \t]*(.*)\z/s) {
      $tasks = 1;
      $li = '<li class="task-list-item">';
      my $checked = $1 eq ' ' ? '' : ' checked';
      $inner = qq(<input type="checkbox"$checked disabled> ) . render($2, !$loose);
    } else {
      $inner = render($text, !$loose);
    }
    if (index($inner, "\n") >= 0) {
      $buf .= $li . ($loose ? "\n" : '') . "$inner\n</li>\n";
    } elsif ($loose) {
      $buf .= "$li\n$inner\n</li>\n";
    } else {
      $buf .= "$li$inner</li>\n";
    }
  }
  $attr .= ' class="contains-task-list"' if $tasks;
  return "<$tag$attr>\n$buf</$tag>";
}

sub collect_refs {
  my ($text) = @_;
  my @out;
  my $marker = '';
  for my $line (split /\n/, $text, -1) {
    if ($marker ne '') {
      $marker = '' if fence_closes($line, $marker);
    } else {
      $marker = fence_open($line);
    }
    if ($marker eq '' && $line =~ /^[ \t]{0,3}\[([^]]+)\][ \t]*:[ \t]*(.*)\z/s) {
      my ($label, $rest) = (ref_label($1), $2);
      my ($url, $title) = split_dest($rest);
      if ($url ne '') {
        $ref_url{$label} = $url;
        $ref_title{$label} = $title;
        next;
      }
    }
    push @out, $line;
  }
  return join "\n", @out;
}

1;

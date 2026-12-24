# Draws the figure for "A data analysis of 'Code was never the hard part'"
# Usage, from this folder: Rscript plot.R out.png
library(ggplot2)
library(patchwork)

insult_thread <- 49222189
hue <- scales::hue_pal()(4)
wording_colors <- c("both" = "grey25", "hard part" = hue[1], "bottleneck" = hue[3])
site_colors <- c("reddit" = hue[4], "Hacker News" = hue[2])
wording_labels <- c("both" = "Both combined", "hard part" = "\"...never the hard part\"", "bottleneck" = "\"...never the bottleneck\"")

hn <- read.csv("hn_comments.csv")
hn$date <- as.Date(hn$date)
hn$wording <- factor(hn$wording, levels = c("hard part", "bottleneck"))
# counted is "no" for false matches, and blank for older comments nobody checked
recent <- hn[hn$date >= "2020-01-01" & hn$counted != "no", ]

# One thread arguing about the phrase has far more matches than any other,
# so the charts over time leave it out
in_thread <- recent$story_id == insult_thread
thread_comments <- sum(in_thread)
recent <- recent[!in_thread, ]

# Comments per half month (1st to 15th, 16th on), with empty ones filled in as zero so the
# smooth sees them. The data stops on Nov 20, so the unfinished half month after Nov 15 is left out.
months <- seq(as.Date("2020-01-01"), as.Date("2026-11-01"), by = "month")
halves <- sort(c(months, months + 15))
halves <- halves[halves < as.Date("2026-11-16")]
in_halves <- recent[recent$date < as.Date("2026-11-16"), ]
in_halves$half <- factor(as.character(halves[findInterval(in_halves$date, halves)]), levels = as.character(halves))
counts <- as.data.frame(table(half = in_halves$half, wording = in_halves$wording))
counts$half <- as.Date(counts$half)
both <- aggregate(Freq ~ half, counts, sum)
both$wording <- "both"
counts <- rbind(both, counts)
counts$wording <- factor(counts$wording, levels = names(wording_labels))

# The smooth is a rolling average where closer half months count more (Gaussian weights).
# Lower smooth_days for a bumpier line
smooth_days <- 45
smoothed <- do.call(rbind, lapply(split(counts, ~wording), function(d) {
  at <- seq(min(d$half), max(d$half), by = 3)
  freq <- sapply(at, function(t) weighted.mean(d$Freq, dnorm(as.numeric(d$half - t), sd = smooth_days)))
  data.frame(half = at, Freq = freq, wording = d$wording[1])
}))
a <- ggplot(smoothed, aes(half + 7, Freq, colour = wording)) +
  geom_line(data = counts, linewidth = 0.4, alpha = 0.6) +
  geom_line(linewidth = 1.5) +
  facet_wrap(~wording, nrow = 1, labeller = as_labeller(wording_labels)) +
  scale_x_date(breaks = as.Date(c("2020-01-01", "2022-01-01", "2024-01-01", "2026-01-01")), date_labels = "%Y",
    date_minor_breaks = "1 year", expand = expansion(mult = 0.04)) +
  scale_y_continuous(breaks = seq(0, 100, 5), minor_breaks = NULL) +
  scale_colour_manual(values = wording_colors, guide = "none") +
  labs(x = NULL, y = "Comments per half month",
    title = "Hacker News comments saying code was never the hard part, by half month",
    subtitle = sprintf("Thin lines are raw counts, thick lines are a rolling average.\nLeaves out one big August 2026 thread (%d comments)", thread_comments)) +
  theme(strip.text = element_text(hjust = 0))

# What people say the hard part is
reddit <- read.csv("reddit_counts.csv")
counted <- strsplit(hn$categories[hn$counted == "yes"], ";")
hn_counts <- sapply(reddit$category, function(k) sum(sapply(counted, function(x) k %in% x)))
said <- rbind(
  data.frame(category = reddit$category, pct = 100 * reddit$comments / 74, site = "reddit"),
  data.frame(category = reddit$category, pct = 100 * hn_counts / length(counted), site = "Hacker News")
)
no_answer <- c("Says the phrase is cope", "Doesn't say")
named <- setdiff(names(sort(tapply(said$pct, said$category, mean))), no_answer)
said$category <- factor(said$category, levels = c(no_answer, named))
said$site <- factor(said$site, levels = names(site_colors))
groups <- c("Names a hard part", "Other responses")
said$group <- factor(ifelse(said$category %in% no_answer, groups[2], groups[1]), levels = groups)
b <- ggplot(said, aes(pct, category, fill = site)) +
  geom_col(position = position_dodge(reverse = TRUE), width = 0.8) +
  facet_wrap(~group, ncol = 1, scales = "free_y", space = "free_y") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05))) +
  scale_y_discrete(labels = scales::label_wrap(40)) +
  scale_fill_manual(values = site_colors, labels = c("reddit (74 comments)", sprintf("Hacker News (%d)", length(counted)))) +
  labs(x = "% of comments since 2024", y = NULL, fill = NULL, title = "What they say the hard part is") +
  theme(legend.position = "bottom", strip.text = element_text(hjust = 0), panel.spacing.y = unit(14, "pt"))

# free() lets the top chart use the full width instead of lining up with the long labels below
p <- free(a) / b + plot_layout(heights = c(1, 1.2)) +
  plot_annotation(caption = "The top charts are through Nov 15, 2026. Claude sorted the comments into categories, and one comment can be in several") &
  theme(text = element_text(size = 14), plot.title = element_text(size = 15), plot.title.position = "plot",
    panel.grid.major.x = element_line())
ggsave(commandArgs(TRUE)[1], p, width = 11, height = 10.5, dpi = 150)

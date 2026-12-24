# Draws the figure for "A data analysis of 'Code was never the hard part'"
# Usage, from this folder: Rscript plot.R out.png
library(ggplot2)
library(patchwork)

insult_thread <- 49222189
hue <- scales::hue_pal()(4)
wording_colors <- c("hard part" = hue[1], "bottleneck" = hue[3])
site_colors <- c("reddit" = hue[4], "Hacker News" = hue[2])
wording_labels <- c("\"...never the hard part\"", "\"...never the bottleneck\"")

hn <- read.csv("hn_comments.csv")
hn$date <- as.Date(hn$date)
hn$wording <- factor(hn$wording, levels = names(wording_colors))
# counted is "no" for false matches, and blank for older comments nobody checked
recent <- hn[hn$date >= "2020-01-01" & hn$counted != "no", ]

# One thread arguing about the phrase has far more matches than any other,
# so both charts over time leave it out
in_thread <- recent$story_id == insult_thread
thread_comments <- sum(in_thread)
recent <- recent[!in_thread, ]

# Comments per half month (1st to 15th, 16th on), with empty ones filled in as zero so the
# smooth sees them. The data stops on Nov 20, so the unfinished half month after Nov 15 is left out.
# A Poisson smooth suits small counts and can't go below zero
months <- seq(as.Date("2020-01-01"), as.Date("2026-11-01"), by = "month")
halves <- sort(c(months, months + 15))
halves <- halves[halves < as.Date("2026-11-16")]
in_halves <- recent[recent$date < as.Date("2026-11-16"), ]
in_halves$half <- factor(as.character(halves[findInterval(in_halves$date, halves)]), levels = as.character(halves))
counts <- as.data.frame(table(half = in_halves$half, wording = in_halves$wording))
counts$half <- as.Date(counts$half)
both <- aggregate(Freq ~ half, counts, sum)
both$wording <- "both"
a <- ggplot(rbind(counts, both), aes(half + 7, Freq, colour = wording)) +
  geom_line(data = both, linewidth = 0.4, alpha = 0.6) +
  geom_point(data = counts, size = 1.8, alpha = 0.45, position = position_dodge(width = 7)) +
  geom_smooth(method = "gam", formula = y ~ s(x), method.args = list(family = poisson), se = FALSE, linewidth = 1.5) +
  scale_x_date(date_breaks = "1 year", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(breaks = seq(0, 100, 2), minor_breaks = NULL, expand = expansion(mult = c(0.03, 0.04))) +
  scale_colour_manual(values = c(both = "grey25", wording_colors), breaks = c("both", names(wording_colors)),
    labels = c("Both combined", wording_labels)) +
  labs(x = NULL, y = "Comments per half month", colour = NULL,
    title = "Hacker News comments saying code was never the hard part, by half month",
    subtitle = sprintf("Dots and thin line are raw counts, thick lines are smoothed. Leaves out one big August 2026 thread (%d comments)", thread_comments)) +
  theme(legend.position = "inside", legend.position.inside = c(0.01, 0.97), legend.justification = c(0, 1))

# Comments per million by year
totals <- read.csv("hn_totals.csv")
per_year <- tapply(totals$posts_and_comments, substr(totals$quarter, 1, 4), sum)
yearly <- as.data.frame(table(year = format(recent$date, "%Y"), wording = recent$wording))
yearly$rate <- 1e6 * yearly$Freq / per_year[as.character(yearly$year)]
b <- ggplot(yearly, aes(year, rate, fill = wording)) +
  geom_col(position = "dodge", show.legend = FALSE) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
  scale_fill_manual(values = wording_colors) +
  labs(x = NULL, y = "Per million posts and comments", title = "By year, also without that thread")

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
c <- ggplot(said, aes(pct, category, fill = site)) +
  geom_col(position = position_dodge(reverse = TRUE), width = 0.8) +
  geom_hline(yintercept = 2.5, linetype = "dashed", colour = "grey40") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05))) +
  scale_y_discrete(labels = scales::label_wrap(22)) +
  scale_fill_manual(values = site_colors, labels = c("reddit (74 comments)", sprintf("Hacker News (%d)", length(counted)))) +
  labs(x = "% of comments since 2024", y = NULL, fill = NULL, title = "What they say the hard part is") +
  theme(legend.position = "bottom")

p <- a / (b | c) + plot_layout(heights = c(1, 1.15)) +
  plot_annotation(caption = "Data is through Nov 20, 2026 (Nov 15 in the top chart). Claude sorted the comments into categories, and one comment can be in several") &
  theme(text = element_text(size = 14), plot.title = element_text(size = 15), plot.title.position = "plot",
    panel.grid.major.x = element_line())
ggsave(commandArgs(TRUE)[1], p, width = 11, height = 9.5, dpi = 150)

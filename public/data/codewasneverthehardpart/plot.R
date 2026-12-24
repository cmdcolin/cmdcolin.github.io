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

# Comments per month, with months that had none filled in as zero so the smooth sees them.
# A Poisson smooth suits small counts and can't go below zero
months <- seq(as.Date("2020-01-01"), max(recent$date), by = "month")
recent$month <- factor(format(recent$date, "%Y-%m-01"), levels = as.character(months))
monthly <- as.data.frame(table(month = recent$month, wording = recent$wording))
monthly$month <- as.Date(monthly$month)
both <- aggregate(Freq ~ month, monthly, sum)
both$wording <- "both"
a <- ggplot(rbind(monthly, both), aes(month + 15, Freq, colour = wording)) +
  geom_point(data = monthly, size = 2, alpha = 0.45, position = position_dodge(width = 14)) +
  geom_smooth(method = "gam", formula = y ~ s(x), method.args = list(family = poisson), se = FALSE, linewidth = 1.5) +
  scale_x_date(date_breaks = "1 year", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(breaks = seq(0, 100, 2), minor_breaks = NULL, expand = expansion(mult = c(0.03, 0.04))) +
  scale_colour_manual(values = c(both = "grey25", wording_colors), breaks = c("both", names(wording_colors)),
    labels = c("Both combined", wording_labels)) +
  labs(x = NULL, y = "Comments per month", colour = NULL,
    title = "Hacker News comments saying code was never the hard part, by month",
    subtitle = sprintf("Dots are monthly counts, lines are smoothed. Leaves out one big August 2026 thread (%d comments)", thread_comments)) +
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
  plot_annotation(caption = "2026 is through Nov 20. Claude sorted the comments into categories, and one comment can be in several") &
  theme(text = element_text(size = 14), plot.title = element_text(size = 15), plot.title.position = "plot",
    panel.grid.major.x = element_line())
ggsave(commandArgs(TRUE)[1], p, width = 11, height = 9.5, dpi = 150)

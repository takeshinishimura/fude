# Practical mapping examples

## Using `ggforce` package

``` r

library(fude)
library(dplyr)
library(sf)
library(ggplot2)
library(ggforce)

d <- read_fude("~/MB0001_2026_2025_38.zip.001", quiet = TRUE, supplementary = TRUE)
b <- read_boundary(d, path = "~/ma", quiet = TRUE)
db <- combine_fude(d, b, city = "松山市", kcity = "興居島", rcom = "^(?!釣島)")
bbox <- sf::st_bbox(db$fude)
```

``` r

ggplot() +
  geom_sf(data = db$rcom, fill = NA) +
  geom_sf(data = db$fude, aes(fill = rcom_romaji)) +
  geom_mark_hull(
    data = db$fude |>
      group_by(rcom) |>
      mutate(
        n = gsub(
          "c\\(|\\)",
          "", 
          paste0(
            "Count of Fude: ", n(), "\n",
            list(table(land_type))
          ))
      ),
    aes(x = point_lng, y = point_lat,
        fill = rcom_romaji,
        label = rcom_romaji,
        description = n),
    colour = NA,
    expand = unit(1, "mm"),
    radius = unit(1, "mm"),
    label.fontsize = 9,
    label.family = "Helvetica",
    label.fill = "white",
    label.colour = "black",
#   label.buffer = unit(0, "pt"),
    con.colour = "black"
  ) +
  coord_sf(
    xlim = c(bbox["xmin"] - 0.02, bbox["xmax"] + 0.02),
    ylim = c(bbox["ymin"] - 0.01, bbox["ymax"] + 0.01)
  ) +
  theme_void() +
  theme(legend.position = "none")
```

![](example3_files/figure-html/gogoshima_en-1.png)

**Source**: Ministry of Agriculture, Forestry and Fisheries, “Fude
Polygon Data (released in FY 2026)” and Ministry of Agriculture,
Forestry and Fisheries, “Agricultural Community Boundary Data (FY 2025)”

## Displaying a wide area map with `cowplot`

If you want to be particular about the details of the map, for example,
execute the following code.

``` r

library(gghighlight)
library(ggrepel)
library(cowplot)

minimap <- ggplot() +
  geom_sf(data = db$city, aes(fill = flag), color = NA) +
  geom_sf_text(data = db$city, aes(label = city_name), family = "Hiragino Sans") +
  gghighlight(flag == 1) +
  geom_sf(data = db$rcom_union, fill = "black", linewidth = 0) +
  theme_void() +
  theme(panel.background = element_rect(fill = "aliceblue")) +
  scale_fill_manual(values = c("white", "gray"))

mainmap <- ggplot() +
  geom_sf(data = db$rcom, fill = "white") +
  geom_sf(data = db$fude, aes(fill = rcom_name)) +
  geom_point(data = db$rcom, aes(x = x, y = y), colour = "gray") +
  geom_text_repel(
    data = db$rcom,
    aes(x = x, y = y, label = rcom_name),
    nudge_x = c(-.01, .01, -.01, -.01, .005, -.008, .01, .01),
    nudge_y = c(.005, .005, 0, .01, -.005, .004, 0, -.005),
    min.segment.length = .01,
    segment.color = "gray",
    size = 3,
    family = "Hiragino Sans"
  ) +
  theme_void() +
  theme(legend.position = "none")

bbox <- sf::st_bbox(db$city[db$city$flag == 1, ])
bbox_rcom <- sf::st_bbox(db$rcom)

ggdraw(mainmap) +
  draw_plot(
    {
      minimap +
        geom_rect(
          aes(
            xmin = bbox_rcom$xmin, xmax = bbox_rcom$xmax,
            ymin = bbox_rcom$ymin, ymax = bbox_rcom$ymax
          ),
          fill = NA,
          colour = "black",
          size = .5
        ) +
        coord_sf(
          xlim = bbox[c("xmin", "xmax")] + c(-.2, .2),
          ylim = bbox[c("ymin", "ymax")],
          expand = FALSE
        ) +
        theme(legend.position = "none")
    },
    x = .7, 
    y = 0,
    width = .3, 
    height = .3
  )
```

![](example3_files/figure-html/matsuyama-1.png)

**出典**：農林水産省「筆ポリゴンデータ（2026年度公開）」および農林水産省「農業集落境界データ（2025年度）」を加工して作成。

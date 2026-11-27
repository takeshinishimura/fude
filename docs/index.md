# fude

`fude` is an R package for working with agricultural parcel boundaries
published by Japan’s Ministry of Agriculture, Forestry and Fisheries
(MAFF). It helps you read and filter Fude Polygon data, link parcels to
agricultural community boundaries, and visualize the results. In
Japanese, *fude* (筆) is a counter used for land parcels.

## Installation

Install the released version from CRAN.

``` r

install.packages("fude")
```

To try the development version, install it from GitHub.

``` r

if (!requireNamespace("pak", quietly = TRUE)) {
  install.packages("pak")
}
pak::pak("takeshinishimura/fude")
```

## Read your own Fude Polygon data

``` r

library(fude)
```

### Download data by prefecture

The example below downloads the 2026 Fude Polygon release for Ehime
Prefecture using the 2025 agricultural community reference year. These
are also the default years for automatic downloads.

``` r

d <- read_fude(pref = "愛媛県", year = 2026, rcom_year = 2025)
ls_fude(d)
```

### Read a local ZIP archive

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
reads ZIP archives containing GeoJSON or FlatGeobuf files. For a split
archive, keep all parts in the same directory and pass the path to the
first part (`.zip.001`).

``` r

d <- read_fude("~/MB0001_2026_2025_38.zip.001")
```

MAFF provides [GeoJSON downloads](https://open.fude.maff.go.jp) and
[FlatGeobuf
downloads](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mb/)
on its Japanese-language data pages.

To save a merged ZIP separately, use
[`merge_split_zip()`](https://takeshinishimura.github.io/fude/reference/merge_split_zip.md).

``` r

merge_split_zip("~/MB0001_2026_2025_38.zip.001")
#> Merging: MB0001_2026_2025_38.zip.001
#> Merging: MB0001_2026_2025_38.zip.002
#> Merging: MB0001_2026_2025_38.zip.003
#> Merging: MB0001_2026_2025_38.zip.004
#> Merging: MB0001_2026_2025_38.zip.005
#> Merge complete: /Users/takeshinishimura/MB0001_2026_2025_38.zip
```

## Filter parcels and link them to community boundaries

Use
[`extract_fude()`](https://takeshinishimura.github.io/fude/reference/extract_fude.md)
to filter parcels by municipality. With community keys in the data, you
can also filter by former municipality (`kcity`) or agricultural
community (`rcom`).

``` r

gogoshima <- extract_fude(d, city = "松山市", kcity = "興居島")
```

Use
[`get_boundary()`](https://takeshinishimura.github.io/fude/reference/get_boundary.md)
to download community boundaries for the prefectures represented in `d`.
Set `rcom_year` to match the reference year of the parcel data. If you
have already downloaded the boundary ZIP files, pass their directory as
`path`.
[農業集落境界データ（2025年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/ma/)

``` r

b <- get_boundary(d, rcom_year = 2025)
```

[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
links parcels to the selected agricultural communities. The example
below maps parcels in eight communities on Gogoshima, Matsuyama.

``` r

library(ggplot2)

map_data <- combine_fude(d, b, city = "松山市", rcom = "由良|北浦|鷲ケ巣|門田|馬磯|泊|御手洗|船越")

ggplot(map_data$fude) +
  geom_sf(aes(fill = rcom_name), alpha = 0.8) +
  guides(fill = guide_legend(reverse = TRUE, title = "興居島の集落別耕地")) +
  theme_void() +
  theme(
    legend.position = "bottom",
    text = element_text(family = "Hiragino Sans")
  )
```

![](reference/figures/README-gogoshima-1.png)

農林水産省「筆ポリゴンデータ（2026年度公開）」および「農業集落境界データ（2025年度）」を加工して作成。

### Explore the map interactively

[`shiny_fude()`](https://takeshinishimura.github.io/fude/reference/shiny_fude.md)
uses the optional packages `shiny`, `leaflet`, and `DT`. To launch the
viewer in an interactive R session, uncomment the last line.

``` r

viewer <- shiny_fude(map_data, rcom = TRUE)
# shiny::shinyApp(ui = viewer$ui, server = viewer$server)
```

## Join MAFF statistics to community boundaries

[`read_ikasudb()`](https://takeshinishimura.github.io/fude/reference/read_ikasudb.md)
joins an Excel or CSV table to agricultural community boundaries by
community key. The example uses an Ehime table with a 2020 community
reference year, so it requests 2020 boundaries. Download the Excel file
from
[地域の農業を見て・知って・活かすDB](https://www.maff.go.jp/j/tokei/census/shuraku_data/)
and adjust the local file path.

``` r

b1 <- get_boundary("愛媛県", rcom_year = 2020)
# b2 <- get_boundary(d, rcom_year = 2020, boundary_type = 2)
# b3 <- get_boundary(d, rcom_year = 2020, boundary_type = 3)
```

``` r

library(dplyr)
library(ggplot2)

community_stats <- b1 |>
  read_ikasudb("~/IA0001_2023_2020_38.xlsx") |>
  mutate(
    地域類型1次分類 = factor(
      地域類型1次分類,
      levels = 1:4,
      labels = c("都市的地域", "平地農業地域", "中間農業地域", "山間農業地域")
    )
  )

ggplot(community_stats) +
  geom_sf(aes(fill = 地域類型1次分類)) +
  scale_fill_brewer(palette = "BuGn", na.translate = FALSE) +
  theme_void() +
  theme(text = element_text(family = "Hiragino Sans"))
```

![](reference/figures/README-ikasu-1.png)

農林水産省「農業集落境界データ（2020年度）」を加工して作成。

# Summarise Fude or land improvement project polygons by region

Summarise Fude or land improvement project polygons by region

## Usage

``` r
summarise_fude(
  data,
  file = NULL,
  level = c("rcom", "kcity", "city", "pref"),
  name_style = "all",
  format = c("tree", "table"),
  by_land_type = FALSE,
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
)
```

## Arguments

- data:

  The list returned by
  [`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
  or
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
  or a single `sf` layer (for example, from
  [`sf::read_sf()`](https://r-spatial.github.io/sf/reference/st_read.html))
  of Fude or land improvement project polygons. Supply one type of
  polygon per call. Input without a boundary join must contain a valid
  agricultural community `key` for every polygon.

- file:

  For tree output, a file path for UTF-8 text. If `NULL`, print to the
  console. An existing file at the specified path is overwritten.

- level:

  The level to summarise. Choose `"rcom"` for agricultural communities,
  `"kcity"` for former municipalities, `"city"` for municipalities, or
  `"pref"` for prefectures.

- name_style:

  Name styles to include. Use `"all"` (the default), or one or more of
  `"kanji"`, `"kana"`, and `"romaji"`. Former municipality names are
  always included as `kcity_name` when the selected level includes them.

- format:

  Choose `"tree"` (the default) or `"table"`.

- by_land_type:

  If `TRUE`, also group by `land_type`. Missing values form a separate
  group. A `land_type` column is required in this case.

- show_year:

  In the tree, show the issue year (or `data_year` for land improvement
  projects) and the agricultural community reference year. For combined
  input, also show the boundary reference year. A shared reference year
  appears once. Different reference years appear together with the Fude
  Polygon year first and the boundary year second, each labelled. If
  `FALSE`, retain only the years that vary across trees.

- show_key:

  In the tree, show region codes after names. A region without a name
  uses its code as its label.

- show_count:

  In the tree, append `/ ...` to region labels to show the number of
  distinct regions at the next level. Zero counts are omitted.

- ascii:

  If `TRUE`, use ASCII branch markers in the tree.

- max_lines:

  The maximum number of tree lines displayed in the console. File output
  and the returned character vector contain the full tree.

## Value

A data frame with one row per region, `issue_year` (or `data_year` for
land improvement projects), and `rcom_year`, and per `land_type` when
requested. `rcom_year` is the reference year recorded for the region
key. For a full
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
result, `boundary_rcom_year` gives the reference year of `data$rcom`. An
unavailable year is `NA`. `key` gives the ten-character region code,
padded with zeros at coarser levels. `pref` gives the two-character
prefecture code. The regional name columns extend through the selected
level and have suffixes `_name` (kanji), `_kana`, and `_romaji`. `count`
counts distinct regions at the next level represented by the input
polygons in each group. `n_polygons` counts original polygons, and
`total_area_ha` reports the total polygon area in hectares.
`median_polygon_area_a` uses the full areas of the original polygons
counted in each group, in ares. Groups with no assigned polygons have an
`NA` median. With `format = "tree"`, invisibly returns a character
vector containing one element per line of the full tree.

## Details

The summary covers the supplied polygons. For a subset of communities,
higher-level totals cover that subset. Each original Fude polygon is
identified by `polygon_uuid` within its issue and reference years.

Land improvement project polygons are identified by `uuid` within each
`data_year` and `rcom_year`. They are counted as polygons. A project
district can comprise several polygons. Area statistics are calculated
from the geometries. Overlapping polygons each contribute their full
area.

For input from
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
municipality and community names are looked up by `key` and `rcom_year`
in the package's tables. Prefecture names at `level = "pref"` are looked
up by prefecture code. An unavailable or ambiguous name is returned as
`NA`. Use
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
first for Fude polygons without keys. For land improvement project
polygons with an unknown reference year, the summary uses the regional
names present in the data. Naming a list element with its original MAFF
filename supplies the years for lookup.

For a full
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
result, region names come from `data$rcom`. The Fude Polygon reference
year is retained alongside the reference year of those boundaries. For
an individual `sf` layer such as `data$fude`, names are looked up using
the reference year in that layer, as for
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
input.

A legacy Fude polygon crossing boundaries is counted once in the
community to which
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
assigned it. Its area is apportioned using the intersection geometries
in `fude_split`. A region may therefore have a positive total area and
zero assigned polygons. Polygons matched by `key` contribute their full
area to the matched region.

With `format = "tree"`, each branch displays its polygon count and total
area in hectares. `level` sets the deepest visible regional level. Child
counts include regions immediately below that level. Separate trees are
shown for each combination of data or issue year, reference year, and
land type when requested.

## See also

[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md),
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
[`ls_fude()`](https://takeshinishimura.github.io/fude/reference/ls_fude.md),
[`summarise_boundary()`](https://takeshinishimura.github.io/fude/reference/summarise_boundary.md)

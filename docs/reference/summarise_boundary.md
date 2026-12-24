# Summarise agricultural community boundaries by region

`summarise_boundary()` summarises prefectures, municipalities, former
municipalities, and agricultural communities in a table or text tree.

## Usage

``` r
summarise_boundary(
  boundary,
  file = NULL,
  level = NULL,
  name_style = "all",
  format = c("tree", "table"),
  show_year = TRUE,
  show_key = TRUE,
  show_count = TRUE,
  ascii = FALSE,
  max_lines = Inf
)
```

## Arguments

- boundary:

  A data frame or a list of data frames with boundary attributes, such
  as the result of
  [`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md)
  or a data frame from
  [`extract_boundary()`](https://takeshinishimura.github.io/fude/reference/extract_boundary.md).
  For prefecture-only data, a `pref_name`, `pref_kana`, or `pref_romaji`
  column is sufficient. For lower levels, include `key` and the
  corresponding region name columns.

- file:

  For tree output, a file path for UTF-8 text. If `NULL`, print to the
  console. An existing file at the specified path is overwritten.

- level:

  Choose `"rcom"` for agricultural communities, `"kcity"` for former
  municipalities, `"city"` for municipalities, or `"pref"` for
  prefectures. The table returns rows at the selected level. The tree
  shows the hierarchy through that level. If `NULL` (the default),
  include all available levels in both formats.

- name_style:

  Name styles to display. Use `"all"` (the default), or one or more of
  `"kanji"`, `"kana"`, and `"romaji"`. Former municipality names use
  `kcity_name` for every style. The table always includes kanji names
  when available.

- format:

  Choose `"tree"` (the default) or `"table"`.

- show_year:

  In the tree, show the agricultural community reference year
  (`rcom_reference_year`) and boundary dataset year (`boundary_year`) in
  the heading. List all known dataset years when more than one is
  present. Use `unknown` when a year is unavailable.

- show_key:

  In the tree, show available region codes after names.

- show_count:

  In the tree, append `/ ...` to region labels to show the number of
  distinct regions at the next available level. Zero counts are omitted.
  Counts include regions immediately below the displayed hierarchy.

- ascii:

  Logical. If `TRUE`, use ASCII branch markers.

- max_lines:

  A non-negative integer or `Inf` (the default). Limits the number of
  tree lines displayed in the console, including headings. When lines
  are omitted, an additional line reports how many. File output and the
  returned character vector contain the full tree.

## Value

With `format = "table"`, a tibble with one row per region, agricultural
community reference year (`rcom_reference_year`), and boundary dataset
year (`boundary_year`). The first two columns are `level`, the regional
level, and `key`, the regional code. `name` contains the kanji name. The
`kana` and `romaji` columns contain the requested additional names.
`count` counts distinct regions at the next available level in the
input. Missing names, codes, and years are reported as `NA`. Both year
columns are character vectors.

With `format = "tree"`, invisibly returns a character vector containing
one element per line of the full tree.

## Details

Nodes are identified by the first 2, 5, 7, or 10 characters of `key`, so
regions with the same name remain distinct. Levels with no label column
across the input are skipped. Any available lower levels are attached to
the nearest displayed parent. When none of the selected names are
available for a region, its code serves as its label. In prefecture-only
data without `key`, rows without a selected name are skipped and
repeated names appear once per reference year. A name that matches a
single prefecture code in the same tree is grouped with that prefecture.
Boundaries spanning multiple reference years are shown as separate trees
with the reference year in each heading.

## See also

[`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md),
[`extract_boundary()`](https://takeshinishimura.github.io/fude/reference/extract_boundary.md),
[`summarise_fude()`](https://takeshinishimura.github.io/fude/reference/summarise_fude.md)

## Examples

``` r
b <- data.frame(
  key = c("3820102001", "3820102002"),
  pref_name = "\u611b\u5a9b\u770c",
  city_name = "\u677e\u5c71\u5e02",
  kcity_name = "\u8208\u5c45\u5cf6\u6751",
  rcom_name = c("\u5fa1\u624b\u6d17", "\u6cca"),
  rcom_romaji = c("Mitarai", "Tomari"),
  rcom_reference_year = 2025L,
  boundary_year = 2025L
)
summarise_boundary(b, format = "table")
#> # A tibble: 5 × 8
#>   level key        name     kana  romaji rcom_reference_year boundary_year count
#>   <chr> <chr>      <chr>    <chr> <chr>  <chr>               <chr>         <int>
#> 1 pref  38         愛媛県   NA    NA     2025                2025              1
#> 2 city  38201      松山市   NA    NA     2025                2025              1
#> 3 kcity 3820102    興居島村 NA    NA     2025                2025              2
#> 4 rcom  3820102001 御手洗   NA    Mitar… 2025                2025              0
#> 5 rcom  3820102002 泊       NA    Tomari 2025                2025              0
summarise_boundary(b, format = "table", level = "city")
#> # A tibble: 1 × 8
#>   level key   name   kana  romaji rcom_reference_year boundary_year count
#>   <chr> <chr> <chr>  <chr> <chr>  <chr>               <chr>         <int>
#> 1 city  38201 松山市 NA    NA     2025                2025              1
summarise_boundary(b, format = "tree", name_style = "kanji", max_lines = 4)
#> Agricultural community boundaries (boundary_year = 2025, rcom_reference_year = 2025)
#> └─ 愛媛県 [38] / 1
#>     └─ 松山市 [38201] / 1
#>         └─ 興居島村 [3820102] / 2
#> ... (2 lines omitted)
summarise_boundary(b["pref_name"], format = "tree", show_year = FALSE)
#> Agricultural community boundaries
#> └─ 愛媛県
summarise_boundary(b, format = "tree", file = tempfile(fileext = ".txt"))
```

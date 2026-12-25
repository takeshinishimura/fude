# Extract a subset of Fude or land improvement project polygon data

`extract_fude()` extracts a subset of Fude or land improvement project
polygon data returned by
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
by year, municipality, former municipality, and/or agricultural
community.

## Usage

``` r
extract_fude(
  data,
  issue_year = NULL,
  city = NULL,
  kcity = "",
  rcom = "",
  data_year = NULL
)
```

## Arguments

- data:

  Fude or land improvement project polygon data returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
  or read directly with
  [`sf::read_sf()`](https://r-spatial.github.io/sf/reference/st_read.html).
  Supply one polygon type per call, as a single data frame or a list of
  data frames.

- issue_year:

  A numeric vector of Fude Polygon release years to extract. If `NULL`,
  all release years are kept.

- city:

  A character vector of municipality names or local government codes
  used to identify target municipalities. If `NULL`, all municipalities
  are kept.

- kcity:

  A character vector of regular expression patterns used to match former
  municipality names in Japanese.

- rcom:

  A character vector of regular expression patterns used to match
  agricultural community names in Japanese.

- data_year:

  A numeric vector of source data years to extract for land improvement
  project polygons. If `NULL`, all data years are kept.

## Value

A data frame containing the extracted subset, returned as an
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) object
for spatial input.

## Details

The community key column name is matched case-insensitively and
standardized to `key`. Keys are stored as ten-character strings, with
leading zeros restored for numeric keys and blank values treated as
missing. Community names are looked up using each polygon's `rcom_year`.
For land improvement project polygons with no reference year, regional
names in the data are used when available. Other inputs with a missing
year use the 2020 lookup. Naming a list element with its original MAFF
filename supplies the years for filtering. Multiple key columns or
invalid nonblank keys cause an error.

Polygons without a community key can only be filtered by municipality
code. A warning is issued if `kcity` or `rcom` is specified and the
result includes these polygons. For Fude polygons without keys, use
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
with community boundaries for spatial matching.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)

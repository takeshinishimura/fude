# Read agricultural community boundary data

`read_boundary()` reads one or more MAFF agricultural community boundary
datasets and returns them as a named list of
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) objects.
ZIP files are downloaded when needed if `path` is `NULL`. The target
prefectures are determined from `data`.

## Usage

``` r
read_boundary(
  data,
  boundary_year = NULL,
  rcom_reference_year = 2025L,
  boundary_type = 1,
  path = NULL,
  suffix = TRUE,
  crs = NULL,
  encoding = "CP932",
  quiet = FALSE
)
```

## Arguments

- data:

  A Fude Polygon data object returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
  a vector of numeric prefecture codes, or a character vector of
  prefecture codes, Japanese prefecture names, municipality codes, or
  ten-character boundary keys.

- boundary_year:

  The source data year of the boundary dataset, as encoded in the MAFF
  file name. If `NULL`, the value of `rcom_reference_year` is used.

- rcom_reference_year:

  The reference year that defines the agricultural communities in the
  dataset, as encoded in the MAFF file name. Supply a single numeric or
  character year listed in
  [rcom_year_id](https://takeshinishimura.github.io/fude/reference/rcom_year_id.md).

- boundary_type:

  Integer specifying the boundary level to read: `1` for agricultural
  community, `2` for former municipality, and `3` for municipality.

- path:

  Path to a directory containing boundary ZIP files. If `NULL`, ZIP
  files are downloaded automatically.

- suffix:

  Logical. If `FALSE`, suffixes are removed from romaji municipality
  names, such as `"-shi"` and `"-ku"`.

- crs:

  Coordinate reference system to transform the output data to. If
  `NULL`, the source CRS is kept.

- encoding:

  Character encoding of the source shapefile attributes, such as
  `"CP932"`.

- quiet:

  Logical. If `TRUE`, suppress messages during download and reading.

## Value

A named list of
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) objects.
Each object includes the `boundary_year` and `rcom_reference_year`
columns.

## Details

In `MA0001_2025_2025_38.zip`, the first `2025` is the source data year
(`boundary_year`), and the second `2025` is the agricultural community
reference year (`rcom_reference_year`). MAFF records the publication
date separately. This function was previously named `get_boundary()`.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)

## Examples

``` r
if (FALSE) { # interactive()
path <- system.file("extdata", "castle.zip", package = "fude")
d <- read_fude(path)
b <- read_boundary(d)
}
```

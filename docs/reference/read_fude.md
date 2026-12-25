# Read Fude Polygon or land improvement project data from a ZIP file

`read_fude()` reads MAFF Fude Polygon or land improvement project
polygon data from a ZIP file and returns the layers as a named list of
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) objects.
Supply `pref` to download a ZIP file. Use `project_type` to select a
land improvement project dataset.

The ZIP archive may contain one or more supported spatial files in
GeoJSON (`.json` or `.geojson`) or FlatGeobuf (`.fgb`) format. The
function also works with ZIP files created manually, provided that the
original file names are preserved.

## Usage

``` r
read_fude(
  path = NULL,
  pref = NULL,
  issue_year = NULL,
  rcom_year = NULL,
  crs = NULL,
  supplementary = FALSE,
  quiet = FALSE,
  project_type = NULL
)
```

## Arguments

- path:

  Path to a ZIP file containing one or more supported spatial files. If
  `NULL`, a ZIP file is downloaded from the MAFF website and cached in
  the current working directory.

- pref:

  Prefecture name or prefecture code used when downloading data. Ignored
  if `path` is supplied.

- issue_year:

  The Fude Polygon release year used in the download file name. Defaults
  to 2026 when downloading Fude polygons. Ignored if `path` is supplied.

- rcom_year:

  The agricultural community reference year used in the download file
  name and to fill missing reference years in local files. Defaults to
  2025 for the default download. Supply this argument when downloading
  another Fude Polygon release. Land improvement project downloads use
  the 2025 reference year.

- crs:

  Coordinate reference system to transform the output layers to. If
  `NULL`, the original CRS is kept.

- supplementary:

  Logical. If `TRUE`, calculate polygon areas and add land-use labels
  when `land_type` is available.

- quiet:

  Logical. If `TRUE`, suppress messages during download and reading.

- project_type:

  For automatic downloads, use `"national"` for nationally administered
  land improvement projects or `"prefectural"` for prefecturally
  administered projects. Both use the 2024 source data. The default,
  `NULL`, downloads Fude polygons. Ignored if `path` is supplied.

## Value

A named list of
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) objects
with `rcom_year` and `local_government_cd` columns. Fude Polygon layers
include `issue_year`. Land improvement project layers include
`data_year`.

## Details

Recorded years are retained. Missing issue years are taken first from
the member name and then from the ZIP name. Missing reference years are
taken from `rcom_year`, the member name, or the ZIP name, in that order.
For example, `MB0001_2026_2025_38.fgb` supplies an issue year of 2026
and a reference year of 2025 even when the enclosing ZIP has a custom
name. When an `MB0001` member has conflicting year information, the
function warns and applies the same precedence.

Land improvement project ZIPs from [MAFF's data
page](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mc/) are
identified by an `MC` file name, such as `MC0001_2024_2025_38.fgb`.
Their column names are standardized to lowercase. The official `uuid`
identifies a project polygon. The `key` column identifies the
agricultural community and preserves leading zeros. In the example name,
2024 is the source `data_year` and 2025 is the `rcom_year`. The original
district code column is retained as `n_tiku_code` for national projects
or `p_tiku_code` for prefectural projects.
[`cite_fude()`](https://takeshinishimura.github.io/fude/reference/cite_fude.md)
uses these columns to determine the project type. The source `area` is
preserved. With `supplementary = TRUE`, the areas calculated from
geometries are given in square metres in `geometry_area` and in ares in
`a`.

## Examples

``` r
path <- system.file("extdata", "castle.zip", package = "fude")
d <- read_fude(path, quiet = TRUE)

if (FALSE) {
national <- read_fude(pref = "38", project_type = "national")
prefectural <- read_fude(pref = "38", project_type = "prefectural")
local <- read_fude("~/MC0001_2024_2025_38.zip")
}
```

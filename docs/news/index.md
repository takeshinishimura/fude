# Changelog

## fude (development version)

- [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
  now reads MAFF land improvement project polygon ZIP files.
- Renamed
  [`get_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md)
  to
  [`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md).
- Added
  [`summarise_fude()`](https://takeshinishimura.github.io/fude/reference/summarise_fude.md)
  to report polygon counts and areas by region, year, and optionally
  land type, as a table or a text tree.
- Added
  [`summarise_boundary()`](https://takeshinishimura.github.io/fude/reference/summarise_boundary.md)
  to display the regional hierarchy as a table or a text tree.
- Renamed the agricultural community reference year argument and output
  column to `rcom_reference_year`.
- Renamed the boundary source data year argument and output column to
  `boundary_year`.
- Renamed the `year` argument of
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
  [`extract_fude()`](https://takeshinishimura.github.io/fude/reference/extract_fude.md),
  and
  [`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
  to `issue_year`.
- Renamed `fill` to `flag` in the municipality and former municipality
  boundary layers.

## fude 0.4.2

CRAN release: 2026-11-28

- Added support for the 2026 Fude Polygon release.
- Added support for agricultural community boundaries for the 2010,
  2015, and 2025 reference years.

## fude 0.4.1

CRAN release: 2026-04-05

- Reduced the number of packages listed in `Imports` and minimized
  optional package dependencies where possible.
- Improved handling of coordinate reference systems (CRS) to ensure
  consistent spatial operations.
- Added support for reading CSV files in addition to Excel files in
  [`read_ikasudb()`](https://takeshinishimura.github.io/fude/reference/read_ikasudb.md).

## fude 0.4.0

CRAN release: 2026-03-01

- Added support for processing data that lack a local government code.
- Renamed the `community` argument to `rcom` in several functions.
- Standardized column names to lowercase.
- Added support for reading data from the MAFF database
  (<https://www.maff.go.jp/j/tokei/census/shuraku_data/>).

## fude 0.3.7

CRAN release: 2024-12-22

- Added support for reading FlatGeobuf files in addition to GeoJSON
  files.
- Enabled handling of agricultural community boundary data without the
  need to load Fude polygons.
- Changed some names in the output list.

## fude 0.3.6

CRAN release: 2024-05-18

- Added columns with additional information for each parcel.

## fude 0.3.5

CRAN release: 2023-10-08

- Simplified the return value of
  [`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
  by eliminating the reduced version of the object.

## fude 0.3.4

CRAN release: 2023-09-19

- Added support for polygon data that is not split.

## fude 0.3.3

CRAN release: 2023-08-18

- Added the ability to easily draw municipal boundaries.

## fude 0.3.2

- Improved the process of eliminating duplicate agricultural community
  names.

## fude 0.3.1

CRAN release: 2023-07-15

- Minor modifications due to elapsed time for samples being too long.

## fude 0.3.0

- Added the ability to combine with agricultural community boundary
  data.

## fude 0.2.0

CRAN release: 2023-06-14

- Improved accuracy of Roman renaming.

## fude 0.1.1

CRAN release: 2023-05-07

- Minor improvements.
- Initial CRAN release.

## fude 0.1.0

- Initial release.

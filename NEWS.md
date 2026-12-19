# fude (development version)

* `read_fude()` now reads MAFF land improvement project polygon ZIP files.
* Added `summarise_fude()` to report parcel counts and areas by region, release year, and optionally land type, as a table or a text tree.
* Added `summarise_boundary()` to display the regional hierarchy as a table or a text tree, with selectable kanji, kana, and romaji labels.
* Renamed the agricultural community reference year argument and output column to `rcom_reference_year`.
* Renamed the boundary source data year argument and output column to `boundary_year`.
* Renamed the `year` argument of `read_fude()`, `extract_fude()`, and `combine_fude()` to `issue_year`.
* Renamed `fill` to `flag` in the municipality and former municipality boundary layers.

# fude 0.4.2

* Added support for the 2026 Fude Polygon release.
* Added support for agricultural community boundaries for the 2010, 2015, and 2025 reference years.

# fude 0.4.1

* Reduced the number of packages listed in `Imports` and minimized optional package dependencies where possible.
* Improved handling of coordinate reference systems (CRS) to ensure consistent spatial operations.
* Added support for reading CSV files in addition to Excel files in `read_ikasudb()`.

# fude 0.4.0

* Added support for processing data that lack a local government code.
* Renamed the `community` argument to `rcom` in several functions.
* Standardized column names to lowercase.
* Added support for reading data from the MAFF database (<https://www.maff.go.jp/j/tokei/census/shuraku_data/>).

# fude 0.3.7

* Added support for reading FlatGeobuf files in addition to GeoJSON files.
* Enabled handling of agricultural community boundary data without the need to load Fude polygons.
* Changed some names in the output list.

# fude 0.3.6

* Added columns with additional information for each parcel.

# fude 0.3.5

* Simplified the return value of `combine_fude()` by eliminating the reduced version of the object.

# fude 0.3.4

* Added support for polygon data that is not split.

# fude 0.3.3

* Added the ability to easily draw municipal boundaries.

# fude 0.3.2

* Improved the process of eliminating duplicate agricultural community names.

# fude 0.3.1

* Minor modifications due to elapsed time for samples being too long.

# fude 0.3.0

* Added the ability to combine with agricultural community boundary data.

# fude 0.2.0

* Improved accuracy of Roman renaming.

# fude 0.1.1

* Minor improvements.
* Initial CRAN release.

# fude 0.1.0

* Initial release.

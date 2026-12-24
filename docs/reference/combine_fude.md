# Combine Fude Polygon data with agricultural community boundary data

`combine_fude()` combines Fude Polygon data with agricultural community
boundary data and returns the polygons associated with the specified
municipality, former municipality, and/or agricultural community.

## Usage

``` r
combine_fude(data, boundary, city, kcity = "", rcom = "", issue_year = NULL)
```

## Arguments

- data:

  A Fude Polygon data object returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).

- boundary:

  Agricultural community boundary data returned by
  [`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md).
  Both datasets must use the same defined coordinate reference system.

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

- issue_year:

  A single numeric Fude Polygon release year or `NULL`. If supplied,
  filter `data` to that release year before joining. Supply `issue_year`
  when polygons without community keys match the target municipality in
  multiple release years.

## Value

A named list of
[`sf::sf()`](https://r-spatial.github.io/sf/reference/sf.html) objects.
The `city` and `kcity` layers contain a `flag` factor with value `1` for
selected regions and `0` for context regions.

## Details

Polygons with agricultural community keys are matched to the selected
boundaries by `key`. If the matched polygons and boundaries have
different known reference years, the function warns and returns the
matches. The same key can refer to different communities across
reference years. For key matches, `fude$rcom_reference_year` records the
parcel key's reference year. Joined region names and
`rcom$rcom_reference_year` come from the boundaries. An error is raised
if the input has keyed polygons, but none of the polygons match the
selected boundaries. Selected boundary parts with the same `key` are
dissolved before matching. Conflicting non-missing attributes for the
same key cause an error.

For polygons without community keys, `fude_split` contains the
intersections with positive area. The `area` and `a` columns, when
present, are recalculated for these pieces. Each original parcel in
`fude` is assigned to the selected community with the largest overlap.
Ties are broken by the smallest `key`.

The `centroid` geometry uses the same CRS as the parcel geometry.
Existing `point_lng` and `point_lat` values are interpreted as WGS 84
longitude and latitude in degrees. For split parcels, the recalculated
`point_lng` and `point_lat` are also returned in degrees.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md),
[`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md)

## Examples

``` r
if (FALSE) { # interactive()
path <- system.file("extdata", "castle.zip", package = "fude")
d <- read_fude(path)
b <- read_boundary(d)
db <- combine_fude(d, b, "\u677e\u5c71\u5e02", "\u57ce\u6771", issue_year = 2022)
}
```

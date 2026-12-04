# List the contents of Fude Polygon data

`ls_fude()` summarizes the contents of a Fude Polygon data object
returned by
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).
It reports the data name, issue year, agricultural community reference
year (`rcom_reference_year`), local government code, prefecture and
municipality names, and number of records.

## Usage

``` r
ls_fude(data)
```

## Arguments

- data:

  A Fude Polygon data object returned by
  [`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md).

## Value

A data frame with one row per combination of data name, issue year,
agricultural community reference year, and local government code. An
unavailable reference year is reported as `NA`.

## See also

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)

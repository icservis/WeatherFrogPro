# Town list

`build.py` makes `Towns.sqlite`, the offline list of towns that the app searches.

## Source

From https://download.geonames.org/export/dump/ (unzip the archives):

- `cities1000.zip`: places with more than 1000 people, and seats of administrative areas
- `admin1CodesASCII.txt`: names of the first-level regions
- `alternateNamesV2.zip`: names in other languages

## Rebuild

Python 3, standard library only. From the repository root:

```sh
python3 -I Tools/towns/build.py \
  --cities /path/to/cities1000.txt \
  --admin1 /path/to/admin1CodesASCII.txt \
  --alternate-names /path/to/alternateNamesV2.txt \
  --out Packages/WeatherFrogKit/Sources/WeatherFrogKit/Resources/Towns.sqlite
```

The same input and the same SQLite version give the same bytes. The date of the data is in the `meta` table.

The folding of names into search keys must match `NameKey.swift`. The package tests check this for every town.

## Licence

The data is from [GeoNames](https://www.geonames.org), licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). See `LICENSE` in the repository root.
Changed: places and names selected, a few wrong Czech names corrected, folded search names added, converted.

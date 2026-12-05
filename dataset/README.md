# Fashion Product Images (Small)

Dataset downloaded with KaggleHub into `dataset/fashion-product-images-small/` and included in this repository. The KaggleHub `.complete` cache marker is excluded; the dataset files themselves are tracked.

- Source: [Kaggle — Fashion Product Images (Small)](https://www.kaggle.com/datasets/paramaggarwal/fashion-product-images-small)
- License listed on Kaggle: MIT
- `styles.csv`: 44,446 product metadata rows.
- `images/<id>.jpg`: 44,441 product images. Five metadata rows do not have a matching image.

The CSV maps each product `id` to an image with the same filename, for example `images/42431.jpg`.

## Website integration

`web-image-map.csv` maps the existing SQL sample catalog (`MaSP`, `MaMau`) to 26 matching Kaggle image IDs. Those 26 JPGs are copied into `web/QLShopWeb/wwwroot/images/kaggle/`, and `sql/24_AnhDatasetKaggle.sql` updates `HinhAnh.DuongDan` to point at them. Run that SQL script after the base schema/data scripts if you recreate the database.

The full Kaggle metadata is kept in this folder; only the selected image paths for the existing 13 sample products are connected to the shop catalog. The Kaggle product IDs are not the shop's `MaSP` values.

To download the dataset again with KaggleHub:

```powershell
python -m pip install kagglehub
```

```python
import kagglehub

path = kagglehub.dataset_download(
    "paramaggarwal/fashion-product-images-small",
    output_dir="dataset/fashion-product-images-small",
)
print("Path to dataset files:", path)
```

# Raw data (never edit)

Put the downloaded file here, unchanged: `data/raw/fraudTest.csv`

1. Go to https://www.kaggle.com/datasets/kartik2112/fraud-detection and click **Download** (you need a free Kaggle account).
2. Unzip the archive. It contains `fraudTrain.csv` and `fraudTest.csv`.
3. Copy **only `fraudTest.csv`** into this folder. Do not open and save it in Excel, because Excel changes dates, card numbers and ZIP codes.

`fraudTest.csv` is larger than GitHub's 100 MB file limit, so it is tracked with Git LFS:

    git lfs install
    git lfs track "data/raw/*.csv"
    git add .gitattributes data/raw/fraudTest.csv
    git commit -m "Add raw Sparkov dataset (unchanged)"

The SHA-256 checksum in `data/dataset_card.md` proves the file has not changed since it was downloaded.

OUT_DIR=/data2/mongod_backup/tmp
TAR_DIR=/data2/mongod_backup
DATE=`date +%Y_%m_%d_%H_%M_%S`
DAYS=7
TAR_BAK="szpl2_prod_$DATE.tar.gz"

mkdir -p $OUT_DIR
cd $OUT_DIR
rm -rf $OUT_DIR/*
mkdir -p $OUT_DIR/$DATE
mongodump --db szpl2_prod --username admin --password "8022523" --authenticationDatabase admin -o $OUT_DIR/$DATE
tar -czvf $TAR_DIR/$TAR_BAK $OUT_DIR/$DATE
scp $TAR_DIR/$TAR_BAK root@172.18.183.146:/mongod_backup/
rm -rf $TAR_DIR/*

OUT_DIR=/prod_data/mongod_backup/tmp
TAR_DIR=/prod_data/mongod_backup
DATE=`date +%Y_%m_%d_%H_%M_%S`
TAR_BAK="szpl2_prod_$DATE.tar.gz"

mkdir -p $OUT_DIR
cd $OUT_DIR
rm -rf $OUT_DIR/*
mkdir -p $OUT_DIR/$DATE
mongodump --db szpl2_prod --username prod_admin --password "pooul8022523" --authenticationDatabase admin -o $OUT_DIR/$DATE
tar -czvf $TAR_DIR/$TAR_BAK $OUT_DIR/$DATE
# scp $TAR_DIR/$TAR_BAK root@10.200.4.112:/mongod_backup/
# rm -rf $TAR_DIR/*

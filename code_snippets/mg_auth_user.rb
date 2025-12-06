def mgdb
  Mongoid.models.first.mongo_client.database
end

mgdb.users.create(
  'durran',
  password: 'password',
  roles:    [Mongo::Auth::Roles::READ_WRITE]
)


# mongo --host s140 -u admin -p '8022523' --authenticationDatabase 'admin'

use admin
db.createUser(
  {
    user: "admin",
    pwd: "8022523",
    roles: [ { role: "root", db: "admin" } ]
  }
)

db.updateUser(
  "admin",
  {
    pwd: "7UfUKi97ge"
  }
)


db.createUser(
    {
        user: "zy",
        pwd: "zy834629845",
        roles: [ { role: "dbOwner", db: "szpl_mgdb_zy" } ]
    }
)

db.changeUserPassword("admin", "LHsaDthJKZ")

#development szpl
# mongo -u admin -p 'aNUp0BKNlZmi' --authenticationDatabase 'admin'

use admin
db.updateUser(
  "admin",
  {
    pwd: "LHsaDthJKZ"
  }
)

db.createUser(
  {
    user: "devops",
    pwd: "peCWxHPjgB",
    roles: [ { role: "readAnyDatabase", db: "admin" } ]
  }
)

#production
# mongo -u admin -p '8022523' --authenticationDatabase 'admin'
# use admin
# db.changeUserPassword("admin", "LHsaDthJKZ")

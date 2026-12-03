const appdb = db.getSiblingDB(process.env.MONGO_INITDB_DATABASE);

appdb.createUser({
    user: "routeflow",
    pwd: process.env.ROUTEFLOW_DB_PASSWORD,
    roles: [
        {
            role: "readWrite",
            db: process.env.MONGO_INITDB_DATABASE
        }
    ]
});

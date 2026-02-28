// Initialize KuzuDB for Prismatic Storage Graph Database
// Create basic schema for the graph database adapter

// Create node tables for different entity types
CREATE NODE TABLE User(id STRING, name STRING, email STRING, created_at TIMESTAMP, PRIMARY KEY(id));
CREATE NODE TABLE Product(id STRING, name STRING, price DOUBLE, category STRING, created_at TIMESTAMP, PRIMARY KEY(id));
CREATE NODE TABLE Session(id STRING, user_id STRING, ip_address STRING, created_at TIMESTAMP, expires_at TIMESTAMP, PRIMARY KEY(id));
CREATE NODE TABLE Tag(id STRING, name STRING, PRIMARY KEY(id));

// Create relationship tables
CREATE REL TABLE FRIENDS(FROM User TO User, since TIMESTAMP);
CREATE REL TABLE PURCHASED(FROM User TO Product, at TIMESTAMP, price DOUBLE);
CREATE REL TABLE TAGGED(FROM Product TO Tag);
CREATE REL TABLE BELONGS_TO(FROM Session TO User);
CREATE REL TABLE VIEWED(FROM User TO Product, at TIMESTAMP);
CREATE REL TABLE SIMILAR_TO(FROM Product TO Product, score DOUBLE);

// Insert sample data for testing
CREATE (:User {id: 'user_1', name: 'Alice Johnson', email: 'alice@example.com', created_at: timestamp('2023-01-15 10:30:00')});
CREATE (:User {id: 'user_2', name: 'Bob Wilson', email: 'bob@example.com', created_at: timestamp('2023-02-20 14:15:00')});
CREATE (:User {id: 'user_3', name: 'Carol Davis', email: 'carol@example.com', created_at: timestamp('2023-03-10 09:45:00')});

CREATE (:Product {id: 'product_1', name: 'Laptop Pro', price: 1299.99, category: 'electronics', created_at: timestamp('2023-01-01 00:00:00')});
CREATE (:Product {id: 'product_2', name: 'Wireless Mouse', price: 49.99, category: 'electronics', created_at: timestamp('2023-01-02 00:00:00')});
CREATE (:Product {id: 'product_3', name: 'Programming Book', price: 39.99, category: 'books', created_at: timestamp('2023-01-03 00:00:00')});
CREATE (:Product {id: 'product_4', name: 'Coffee Mug', price: 12.99, category: 'home', created_at: timestamp('2023-01-04 00:00:00')});

CREATE (:Tag {id: 'tag_1', name: 'premium'});
CREATE (:Tag {id: 'tag_2', name: 'bestseller'});
CREATE (:Tag {id: 'tag_3', name: 'new'});

// Create sample relationships
MATCH (u1:User {id: 'user_1'}), (u2:User {id: 'user_2'}) CREATE (u1)-[:FRIENDS {since: timestamp('2023-03-01 12:00:00')}]->(u2);
MATCH (u2:User {id: 'user_2'}), (u3:User {id: 'user_3'}) CREATE (u2)-[:FRIENDS {since: timestamp('2023-03-15 10:30:00')}]->(u3);

MATCH (u1:User {id: 'user_1'}), (p1:Product {id: 'product_1'}) CREATE (u1)-[:PURCHASED {at: timestamp('2023-03-20 15:30:00'), price: 1299.99}]->(p1);
MATCH (u1:User {id: 'user_1'}), (p2:Product {id: 'product_2'}) CREATE (u1)-[:PURCHASED {at: timestamp('2023-03-20 15:35:00'), price: 49.99}]->(p2);
MATCH (u2:User {id: 'user_2'}), (p3:Product {id: 'product_3'}) CREATE (u2)-[:PURCHASED {at: timestamp('2023-03-25 11:20:00'), price: 39.99}]->(p3);

MATCH (p1:Product {id: 'product_1'}), (t1:Tag {id: 'tag_1'}) CREATE (p1)-[:TAGGED]->(t1);
MATCH (p1:Product {id: 'product_1'}), (t2:Tag {id: 'tag_2'}) CREATE (p1)-[:TAGGED]->(t2);
MATCH (p3:Product {id: 'product_3'}), (t2:Tag {id: 'tag_2'}) CREATE (p3)-[:TAGGED]->(t2);

MATCH (u1:User {id: 'user_1'}), (p3:Product {id: 'product_3'}) CREATE (u1)-[:VIEWED {at: timestamp('2023-03-18 14:20:00')}]->(p3);
MATCH (u2:User {id: 'user_2'}), (p1:Product {id: 'product_1'}) CREATE (u2)-[:VIEWED {at: timestamp('2023-03-22 16:45:00')}]->(p1);

MATCH (p1:Product {id: 'product_1'}), (p2:Product {id: 'product_2'}) CREATE (p1)-[:SIMILAR_TO {score: 0.8}]->(p2);
MATCH (p2:Product {id: 'product_2'}), (p1:Product {id: 'product_1'}) CREATE (p2)-[:SIMILAR_TO {score: 0.8}]->(p1);
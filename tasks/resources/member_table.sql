-- Keep this schema shared by database-create-tables and database_api's SQLx test fixture.
-- Use snake_case names to behave consistently across MySQL and PostgreSQL.
CREATE TABLE IF NOT EXISTS member (
    membership_id integer NOT NULL PRIMARY KEY,
    prename varchar(255) NOT NULL,
    surname varchar(255) NOT NULL,
    title varchar(15) DEFAULT NULL,
    is_male boolean NOT NULL,
    street varchar(255) NOT NULL,
    house_number varchar(255) NOT NULL,
    zip_code varchar(255) NOT NULL,
    city varchar(255) NOT NULL,
    is_active boolean NOT NULL,
    is_founding_member boolean NOT NULL DEFAULT FALSE,
    is_honorary_member boolean NOT NULL DEFAULT FALSE,
    is_contributionfree boolean NOT NULL DEFAULT FALSE,
    contributor_since_year int DEFAULT NULL,
    phone_number varchar(255) DEFAULT NULL,
    mobile_number varchar(255) DEFAULT NULL,
    email varchar(255) DEFAULT NULL,
    accountholder_prename varchar(255) DEFAULT NULL,
    accountholder_surname varchar(255) DEFAULT NULL,
    iban varchar(255) NOT NULL,
    bic varchar(255) NOT NULL,
    has_gau_ehrenzeichen boolean NOT NULL DEFAULT FALSE,
    is_ehrenschriftfuehrer boolean NOT NULL DEFAULT FALSE,
    is_ehrenvorstand boolean NOT NULL DEFAULT FALSE,
    is_member_of_board boolean NOT NULL DEFAULT FALSE
);

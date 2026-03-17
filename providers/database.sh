#!/bin/bash

database='data/users.db'
db="$database"

init_db() {
    sqlite3 "$database" "
    CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        first_name TEXT NOT NULL,
        last_name TEXT NOT NULL,
        username TEXT UNIQUE NOT NULL,
        password TEXT NOT NULL,
        user_type TEXT DEFAULT 'free'
    );
    CREATE TABLE IF NOT EXISTS categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        name TEXT NOT NULL
    );
    CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id INTEGER,
        description TEXT
    );
    CREATE TABLE IF NOT EXISTS budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        category_id INTEGER,
        amount REAL NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS income (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        amount REAL NOT NULL,
        source TEXT,
        description TEXT
    );
    CREATE TABLE IF NOT EXISTS recurring_expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        category_id INTEGER,
        description TEXT NOT NULL,
        day_of_month INTEGER DEFAULT 1,
        last_applied TEXT
    );
    "

    # Add user_type column to existing users table if it doesn't exist
    sqlite3 "$database" "ALTER TABLE users ADD COLUMN user_type TEXT DEFAULT 'free';" 2>/dev/null

    # Seed default categories if none exist
    local count
    count=$(sqlite3 "$database" "SELECT COUNT(*) FROM categories WHERE user_id IS NULL;")
    if [[ "$count" -eq 0 ]]; then
        sqlite3 "$database" "INSERT INTO categories (user_id, name) VALUES
            (NULL, 'Food'),
            (NULL, 'Transport'),
            (NULL, 'Bills'),
            (NULL, 'Shopping'),
            (NULL, 'Other'),
            (NULL, 'Rent'),
            (NULL, 'Entertainment'),
            (NULL, 'Health'),
            (NULL, 'Education');"
    fi
}

init_db

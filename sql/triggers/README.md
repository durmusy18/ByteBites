
# Database Triggers

This directory contains SQL trigger definitions for the ByteBites database.

Triggers enforce business rules and maintain data integrity that cannot be guaranteed by standard SQL constraints.

## Execution Order

1. Execute `sql/schema.sql`.
2. Run `sql/seed.py` to populate the database.
3. Execute the SQL trigger files in this directory.
4. Start the Flask application.

## Important Notes

- The triggers must be created after the seed process is completed.
- Trigger definitions should not be duplicated in `schema.sql`.
- Each team member is responsible for the triggers related to their own tables.
- All trigger files must be compatible with MySQL 8.0.

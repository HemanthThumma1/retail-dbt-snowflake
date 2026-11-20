# Retail dbt Snowflake Lab

Practice your first task as a data engineer on a team that uses GitHub, dbt Core, and Snowflake. You will play two roles: first, the teammate who puts a starter project in GitHub; then, the new joiner who clones it, runs it in an isolated development schema, and opens a pull request.

**GitHub stores the code. Your laptop runs the dbt CLI. Snowflake runs the SQL and stores the resulting tables and views.** This project uses local dbt Core; you do not need a dbt Cloud account or a Snowflake-to-GitHub integration.

## What the project builds

| Layer | Files | What they do |
|---|---|---|
| Seeds | `seeds/raw_*.csv` | Three fictional datasets: 6 customers, 10 orders, 15 order items. dbt loads these CSVs as tables ([dbt seed docs](https://docs.getdbt.com/docs/build/seeds)). |
| Staging | `models/staging/` | Three views with clean names, typed dates, normalized order statuses, and calculated line totals. |
| Marts | `models/marts/` | `fct_orders`: one row per order. `mart_customer_sales`: one row per customer, including customers who have no completed orders. |
| Tests | Model YAML files and `tests/` | Check IDs, status values, relationships, and reconcile completed-order counts and revenue back to the line items. |

Follow the SQL from `raw_order_items` through `stg_order_items` and `fct_orders` to `mart_customer_sales`. `ref()` connects each model to its inputs so dbt can build them in dependency order ([dbt seed and `ref()` docs](https://docs.getdbt.com/docs/build/seeds), [dbt build docs](https://docs.getdbt.com/reference/commands/build)).

## Put the starter in your GitHub

Create a **private, empty** repository named `retail-dbt-snowflake` in your personal GitHub. Do not have GitHub add a README, license, or `.gitignore`; the starter already includes its own README and `.gitignore`. Unzip the download, open a terminal in the extracted `retail-dbt-snowflake` folder, replace `YOUR_GITHUB_USERNAME`, and run these commands ([GitHub import guide](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)):

```bash
git init -b main
git add .
git status --short
git commit -m "Add retail dbt Snowflake starter project"
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/retail-dbt-snowflake.git
git push -u origin main
```

If Git requests an author name and email, configure your own Git identity and retry. Before committing, check that you see `dbt_project.yml`, `models/`, and `seeds/`, and no passwords, private keys, or local profiles.

## Clone it as the new joiner

From the extracted folder, run `cd ..` to get to its parent. Clone into a separate folder to simulate starting fresh with the link your team gave you ([GitHub cloning guide](https://docs.github.com/en/repositories/creating-and-managing-repositories/cloning-a-repository)):

```bash
git clone https://github.com/YOUR_GITHUB_USERNAME/retail-dbt-snowflake.git retail-dbt-work
cd retail-dbt-work
git status
```

Use Python 3.12. On macOS/Linux, install the pinned dependencies into a virtual environment. The project directory is the one containing `dbt_project.yml`.

```bash
python3.12 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
dbt --version
```

On Windows with Python installed, you can use Git Bash for the commands in this guide. To create and activate the virtual environment there, use `py -3.12 -m venv .venv` and `source .venv/Scripts/activate`, then run the same pip and dbt commands.

## Prepare Snowflake and connect dbt

### Create a dev workspace

In a SQL worksheet in your personal Snowsight account, get the values that go into the profile ([Snowflake connection settings](https://docs.snowflake.com/En/user-guide/gen-conn-config), [account identifier format](https://docs.snowflake.com/en/user-guide/admin-account-identifier)):

```sql
select
    current_organization_name() || '-' || current_account_name() as account_identifier,
    current_user() as snowflake_user;
```

Run `setup/snowflake_bootstrap.sql` in your worksheet if you have the required `SECURITYADMIN` and `SYSADMIN` roles. The script creates `RETAIL_DBT_LAB.DBT_DEV`, an X-Small warehouse named `RETAIL_DBT_WH` with 60-second auto-suspend, and a dedicated `RETAIL_DBT_DEV_ROLE`. Run the commented-out `GRANT ROLE ... TO USER ...` separately under `SECURITYADMIN` after replacing the placeholder with your actual Snowflake user. The script deliberately does not create a new login or grant write access outside the lab schema.

At work, an administrator or onboarding process would typically give you these development details. Do not run the bootstrap script in a company account; ask for the approved development role, warehouse, database, personal schema, and authentication method instead.

### Configure authentication and the local profile

The example uses an encrypted RSA key pair. Create it on your computer, outside the repo, using OpenSSL. Use a new filename if the files already exist, and keep the passphrase you choose for the environment variable below ([Snowflake key-pair guide](https://docs.snowflake.com/en/user-guide/key-pair-auth)).

```bash
mkdir -p ~/.snowflake
(umask 077; openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM \
  -v2 aes-256-cbc -out ~/.snowflake/retail_dbt_key.p8)
openssl rsa -in ~/.snowflake/retail_dbt_key.p8 -pubout \
  -out ~/.snowflake/retail_dbt_key.pub
```

Open `~/.snowflake/retail_dbt_key.pub`, copy the public key body without the `BEGIN` and `END` lines, and join it into one line. In Snowsight, register it using a role with permission to manage authentication for your user. The SQL below adds a separate named key restricted to this lab role rather than replacing an existing key ([Snowflake key-pair guide](https://docs.snowflake.com/en/user-guide/key-pair-auth), [named key syntax](https://docs.snowflake.cn/en/sql-reference/sql/alter-user-add-key-pair)):

```sql
ALTER USER YOUR_SNOWFLAKE_USERNAME ADD KEY PAIR RETAIL_DBT_LAB_KEY
    PUBLIC_KEY = 'PASTE_PUBLIC_KEY_BODY_HERE'
    ROLE_RESTRICTION = 'RETAIL_DBT_DEV_ROLE';
```

Create the dbt profile on your computer. If `~/.dbt/profiles.yml` already exists, append the `retail_lab:` block rather than overwriting your other profiles. Replace the sample `account` and `user` in the local profile, not in the committed template ([dbt Snowflake connection guide](https://docs.getdbt.com/docs/local/connect-data-platform/snowflake-setup)).

```bash
mkdir -p ~/.dbt
cp -n setup/profiles.example.yml ~/.dbt/profiles.yml
export SNOWFLAKE_PRIVATE_KEY_PATH="$HOME/.snowflake/retail_dbt_key.p8"
read -r -s -p "Snowflake private-key passphrase: " DBT_ENV_SECRET_SNOWFLAKE_KEY_PASSPHRASE
printf '\n'
export DBT_ENV_SECRET_SNOWFLAKE_KEY_PASSPHRASE
```

Re-export the two variables in a new terminal session when needed. Keep the private key and passphrase off GitHub. If your company uses browser SSO, follow its instructions; for an account configured for it, the dbt profile uses `authenticator: externalbrowser` instead of the two private-key fields ([dbt Snowflake connection guide](https://docs.getdbt.com/docs/local/connect-data-platform/snowflake-setup)).

## Run and verify the baseline

From `retail-dbt-work`, run the connection check first. If `dbt debug` passes, `dbt build` loads the seeds, builds the models, and runs the tests in dependency order ([dbt build docs](https://docs.getdbt.com/reference/commands/build)).

```bash
dbt debug --target dev
dbt build --target dev
```

Then check the outputs in a Snowsight worksheet:

```sql
use role RETAIL_DBT_DEV_ROLE;
use warehouse RETAIL_DBT_WH;

select customer_id, completed_order_count, completed_revenue
from RETAIL_DBT_LAB.DBT_DEV.MART_CUSTOMER_SALES
order by customer_id;

select
    count(*) as customer_count,
    sum(completed_order_count) as completed_orders,
    sum(completed_revenue) as completed_revenue
from RETAIL_DBT_LAB.DBT_DEV.MART_CUSTOMER_SALES;
```

| Customer ID | Completed orders | Completed revenue |
|---:|---:|---:|
| 1 | 3 | 82.00 |
| 2 | 2 | 60.00 |
| 3 | 1 | 24.00 |
| 4 | 0 | 0.00 |
| 5 | 0 | 0.00 |
| 6 | 0 | 0.00 |

Expected totals: **6 customers, 6 completed orders, and 166.00 in completed revenue**. Cancelled, pending, and refunded orders still appear in `fct_orders`, but do not contribute to these customer sales metrics.

## Your first practice ticket: RET-101

**Request:** Add `last_completed_order_date` to `mart_customer_sales`. Find the latest completed order date for each customer, and keep it `NULL` for customers with no completed orders.

```bash
git switch main
git pull --ff-only
git switch -c feature/ret-101-last-completed-order
```

1. Trace `order_date` from `stg_orders` through `fct_orders`. Make the change in `models/marts/mart_customer_sales.sql`, then document the column in `models/marts/marts.yml`. Try it yourself first: the new calculation belongs where the model already groups completed orders by customer.
2. Run the command below to build the changed model and run its tests after the baseline exists. If the dev schema is empty, run the full `dbt build --target dev` first ([dbt selection syntax](https://docs.getdbt.com/reference/node-selection/syntax)).
3. Verify dates `2025-02-20`, `2025-02-18`, and `2025-02-12` for customers 1, 2, and 3 respectively. Customers 4, 5, and 6 should get `NULL`, and the baseline totals should not change.

```bash
dbt build --target dev --select mart_customer_sales
git diff
git add models/marts/mart_customer_sales.sql models/marts/marts.yml
git commit -m "Add last completed order date to customer sales"
git push -u origin feature/ret-101-last-completed-order
```

Open a pull request in GitHub from the feature branch to `main`. In the description, explain what changed, how you verified it, and which edge case you checked. On a real team, wait for review and let the team’s deployment process handle production.

## Troubleshooting

- **Connection failure:** Make sure `account` is the identifier, not a full URL. Check the Snowflake username, registered public key, private-key path, and passphrase in the current terminal.
- **Role or privilege failure:** Confirm your user was granted `RETAIL_DBT_DEV_ROLE`, and that the role can use the warehouse, database, and schema and create tables and views in the dev schema.
- **Empty results:** Confirm you ran `dbt build`, not only `dbt run`, on your first pass. The build loads the CSVs that the models depend on ([dbt build docs](https://docs.getdbt.com/reference/commands/build)).
- **Profile not found:** Run from the folder with `dbt_project.yml` and confirm your local `~/.dbt/profiles.yml` contains the top-level name `retail_lab`.

In a real project, the input data may already be loaded into Snowflake and declared as dbt sources rather than shipped as CSVs. The seeds here remove that external dependency so you can concentrate on the GitHub, dbt, and Snowflake developer loop.

-- LAB BUỔI 1: KHỞI TẠO MÔ HÌNH OLTP CHUẨN HÓA (SCHEMA CORE)
-- Hệ quản trị: PostgreSQL 16

CREATE SCHEMA IF NOT EXISTS core;

-- 1. Bảng Danh mục sản phẩm (core.categories)
CREATE TABLE IF NOT EXISTS core.categories (
    category_id     VARCHAR(20)  PRIMARY KEY,
    category_name   VARCHAR(150) NOT NULL,
    description     TEXT,
    source_system   VARCHAR(50)  NOT NULL,
    ingested_at     TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_categories_name UNIQUE (category_name)
);

-- 2. Bảng Khách hàng (core.customers)
CREATE TABLE IF NOT EXISTS core.customers (
    customer_id      VARCHAR(20)  PRIMARY KEY,
    full_name        VARCHAR(150) NOT NULL,
    email            VARCHAR(255) NOT NULL,
    phone            VARCHAR(20),
    customer_segment VARCHAR(50)  NOT NULL,
    status           VARCHAR(20)  NOT NULL,
    registered_at    TIMESTAMPTZ  NOT NULL,
    source_system    VARCHAR(50)  NOT NULL,
    ingested_at      TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_customers_email        UNIQUE (email),
    CONSTRAINT chk_customers_email_fmt   CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT chk_customers_status      CHECK (status IN ('active', 'inactive'))
);

-- 3. Bảng Sản phẩm (core.products)
CREATE TABLE IF NOT EXISTS core.products (
    product_id     VARCHAR(20)    PRIMARY KEY,
    category_id    VARCHAR(20)    NOT NULL,
    sku            VARCHAR(50),
    product_name   VARCHAR(255)   NOT NULL,
    selling_price  NUMERIC(14,2)  NOT NULL,
    cost_price     NUMERIC(14,2)  NOT NULL,
    status         VARCHAR(20)    NOT NULL,
    source_system  VARCHAR(50)    NOT NULL,
    ingested_at    TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at     TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_products_category      FOREIGN KEY (category_id) REFERENCES core.categories(category_id),
    CONSTRAINT uq_products_sku           UNIQUE (sku),
    CONSTRAINT chk_products_selling      CHECK (selling_price >= 0),
    CONSTRAINT chk_products_cost         CHECK (cost_price >= 0),
    CONSTRAINT chk_products_status       CHECK (status IN ('active', 'inactive', 'discontinued'))
);

-- 4. Bảng Đơn hàng (core.orders)
CREATE TABLE IF NOT EXISTS core.orders (
    order_id         VARCHAR(20)    PRIMARY KEY,
    customer_id      VARCHAR(20)    NOT NULL,
    order_date       TIMESTAMPTZ    NOT NULL,
    channel          VARCHAR(20)    NOT NULL,
    status           VARCHAR(20)    NOT NULL,
    gross_amount     NUMERIC(14,2)  NOT NULL,
    discount_amount  NUMERIC(14,2)  NOT NULL DEFAULT 0,
    net_amount       NUMERIC(14,2)  NOT NULL,
    source_system    VARCHAR(50)    NOT NULL,
    ingested_at      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_orders_customer        FOREIGN KEY (customer_id) REFERENCES core.customers(customer_id),
    CONSTRAINT chk_orders_channel        CHECK (channel IN ('web', 'mobile_app', 'social')),
    CONSTRAINT chk_orders_status         CHECK (status IN ('pending', 'confirmed', 'shipped', 'completed', 'cancelled')),
    CONSTRAINT chk_orders_gross          CHECK (gross_amount >= 0),
    CONSTRAINT chk_orders_discount       CHECK (discount_amount >= 0 AND discount_amount <= gross_amount),
    CONSTRAINT chk_orders_net            CHECK (net_amount >= 0)
);

-- 5. Bảng Chi tiết đơn hàng (core.order_items)
CREATE TABLE IF NOT EXISTS core.order_items (
    order_item_id    VARCHAR(20)    PRIMARY KEY,
    order_id         VARCHAR(20)    NOT NULL,
    product_id       VARCHAR(20)    NOT NULL,
    quantity         INTEGER        NOT NULL,
    unit_price       NUMERIC(14,2)  NOT NULL,
    gross_amount     NUMERIC(14,2)  NOT NULL,
    discount_amount  NUMERIC(14,2)  NOT NULL DEFAULT 0,
    net_amount       NUMERIC(14,2)  NOT NULL,
    source_system    VARCHAR(50)    NOT NULL,
    ingested_at      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_order_items_order      FOREIGN KEY (order_id)   REFERENCES core.orders(order_id),
    CONSTRAINT fk_order_items_product    FOREIGN KEY (product_id) REFERENCES core.products(product_id),
    CONSTRAINT chk_order_items_qty       CHECK (quantity > 0),
    CONSTRAINT chk_order_items_price     CHECK (unit_price >= 0),
    CONSTRAINT chk_order_items_gross     CHECK (gross_amount >= 0),
    CONSTRAINT chk_order_items_discount  CHECK (discount_amount >= 0 AND discount_amount <= gross_amount),
    CONSTRAINT chk_order_items_net       CHECK (net_amount >= 0)
);

-- 6. Bảng Thanh toán (core.payments)
CREATE TABLE IF NOT EXISTS core.payments (
    payment_id       VARCHAR(20)    PRIMARY KEY,
    order_id         VARCHAR(20)    NOT NULL,
    payment_date     TIMESTAMPTZ    NOT NULL,
    payment_method   VARCHAR(20)    NOT NULL,
    amount           NUMERIC(14,2)  NOT NULL,
    status           VARCHAR(20)    NOT NULL,
    transaction_ref  VARCHAR(100),
    source_system    VARCHAR(50)    NOT NULL,
    ingested_at      TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMPTZ    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_payments_order         FOREIGN KEY (order_id) REFERENCES core.orders(order_id),
    CONSTRAINT chk_payments_method       CHECK (payment_method IN ('cash', 'bank_transfer', 'card', 'e_wallet')),
    CONSTRAINT chk_payments_amount       CHECK (amount > 0),
    CONSTRAINT chk_payments_status       CHECK (status IN ('pending', 'success', 'failed', 'refunded'))
);

CREATE OR REPLACE FUNCTION core.fn_check_payment_date()
RETURNS TRIGGER AS $$
DECLARE
    v_order_date TIMESTAMPTZ;
BEGIN
    SELECT order_date INTO v_order_date
    FROM core.orders
    WHERE order_id = NEW.order_id;

    IF v_order_date IS NOT NULL AND NEW.payment_date < v_order_date THEN
        RAISE EXCEPTION 'Vi phạm quy tắc: payment_date (%) nhỏ hơn order_date (%) của đơn hàng %',
            NEW.payment_date, v_order_date, NEW.order_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_check_payment_date ON core.payments;
CREATE TRIGGER trg_check_payment_date
    BEFORE INSERT OR UPDATE ON core.payments
    FOR EACH ROW
    EXECUTE FUNCTION core.fn_check_payment_date();

-- INDEX PHỤC VỤ TRA CỨU, INCREMENTAL LOAD & BÁO CÁO KPI

CREATE INDEX IF NOT EXISTS idx_categories_updated_at   ON core.categories (updated_at);

CREATE INDEX IF NOT EXISTS idx_customers_status        ON core.customers (status);
CREATE INDEX IF NOT EXISTS idx_customers_segment       ON core.customers (customer_segment);
CREATE INDEX IF NOT EXISTS idx_customers_updated_at    ON core.customers (updated_at);

CREATE INDEX IF NOT EXISTS idx_products_category_id    ON core.products (category_id);
CREATE INDEX IF NOT EXISTS idx_products_status         ON core.products (status);
CREATE INDEX IF NOT EXISTS idx_products_updated_at     ON core.products (updated_at);

CREATE INDEX IF NOT EXISTS idx_orders_customer_id      ON core.orders (customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_order_date       ON core.orders (order_date);
CREATE INDEX IF NOT EXISTS idx_orders_status_date      ON core.orders (status, order_date);
CREATE INDEX IF NOT EXISTS idx_orders_channel          ON core.orders (channel);
CREATE INDEX IF NOT EXISTS idx_orders_updated_at       ON core.orders (updated_at);

CREATE INDEX IF NOT EXISTS idx_order_items_order_id    ON core.order_items (order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_product_id  ON core.order_items (product_id);
CREATE INDEX IF NOT EXISTS idx_order_items_updated_at  ON core.order_items (updated_at);

CREATE INDEX IF NOT EXISTS idx_payments_order_id       ON core.payments (order_id);
CREATE INDEX IF NOT EXISTS idx_payments_payment_date   ON core.payments (payment_date);
CREATE INDEX IF NOT EXISTS idx_payments_status         ON core.payments (status);
CREATE INDEX IF NOT EXISTS idx_payments_updated_at     ON core.payments (updated_at);
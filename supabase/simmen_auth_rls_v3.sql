-- ============================================================================
-- SIMMEN V3 MIGRATION: SUPABASE AUTH (JWT) + ROW LEVEL SECURITY (RLS)
-- Chạy script này trong Supabase Dashboard -> SQL Editor
-- Mục tiêu:
-- 1) Liên kết public.users với auth.users qua cột auth_uid (UUID)
-- 2) Tạo Trigger tự động tạo hồ sơ public.users khi user đăng ký qua Supabase Auth
-- 3) Tạo RPC resolve_login_email(identifier) để đăng nhập bằng username/SĐT/email
-- 4) Bật RLS trên toàn bộ 8 bảng + bảo vệ Storage bucket 'products'
-- 5) Cập nhật RPC create_order & cancel_order kiểm tra đúng auth.uid()
-- 6) Đồng bộ sẵn 5 tài khoản mẫu vào auth.users (mật khẩu giữ nguyên '123')
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- 1. Thêm cột auth_uid liên kết sang auth.users và bỏ ràng buộc lưu mật khẩu ở public.users
ALTER TABLE public.users
    ADD COLUMN IF NOT EXISTS auth_uid UUID UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public.users
    ALTER COLUMN password DROP NOT NULL;

CREATE INDEX IF NOT EXISTS idx_users_auth_uid ON public.users(auth_uid);

-- 2. Hàm helper xác định user_id hiện tại & quyền Admin từ JWT (auth.uid())
CREATE OR REPLACE FUNCTION public.current_user_id()
RETURNS INT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT user_id
    FROM public.users
    WHERE auth_uid = auth.uid()
      AND active = TRUE
    LIMIT 1;
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.users
        WHERE auth_uid = auth.uid()
          AND role = 1
          AND active = TRUE
    );
$$;

-- 3. RPC hỗ trợ đăng nhập bằng username / SĐT / email mà KHÔNG mở quyền đọc bảng users cho anon
CREATE OR REPLACE FUNCTION public.resolve_login_email(p_identifier TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_clean TEXT := trim(COALESCE(p_identifier, ''));
    v_email TEXT;
    v_active BOOLEAN;
BEGIN
    IF v_clean = '' THEN
        RETURN NULL;
    END IF;

    SELECT email, active
    INTO v_email, v_active
    FROM public.users
    WHERE username = v_clean
       OR email = v_clean
       OR phone = v_clean
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    IF v_active = FALSE THEN
        RAISE EXCEPTION 'Tài khoản của bạn đang bị khóa. Vui lòng liên hệ SIMMEN.';
    END IF;

    RETURN v_email;
END;
$$;

-- 4. Chống tự nâng quyền role / active khi user tự cập nhật hồ sơ cá nhân
CREATE OR REPLACE FUNCTION public.protect_user_privilege_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF (NEW.role IS DISTINCT FROM OLD.role OR NEW.active IS DISTINCT FROM OLD.active)
       AND NOT public.is_admin()
       AND current_user NOT IN ('postgres', 'supabase_admin', 'service_role') THEN
        RAISE EXCEPTION 'Bạn không có quyền thay đổi vai trò hoặc trạng thái tài khoản';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_user_privilege ON public.users;
CREATE TRIGGER trg_protect_user_privilege
    BEFORE UPDATE ON public.users
    FOR EACH ROW
    EXECUTE FUNCTION public.protect_user_privilege_columns();

-- 5. Trigger tự động tạo hoặc liên kết bản ghi public.users khi có user mới trong auth.users
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_username TEXT;
    v_full_name TEXT;
    v_phone TEXT;
    v_address TEXT;
BEGIN
    v_username := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'username', '')), '');
    IF v_username IS NULL THEN
        v_username := split_part(COALESCE(NEW.email, 'user'), '@', 1) || '_' || substr(NEW.id::TEXT, 1, 6);
    END IF;

    v_full_name := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'full_name', '')), '');
    IF v_full_name IS NULL THEN
        v_full_name := v_username;
    END IF;

    v_phone := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'phone', '')), '');
    v_address := NULLIF(trim(COALESCE(NEW.raw_user_meta_data->>'address', '')), '');

    -- Nếu email đã tồn tại trong public.users (tài khoản seed cũ), chỉ liên kết auth_uid
    UPDATE public.users
    SET auth_uid = NEW.id
    WHERE email = NEW.email
      AND auth_uid IS NULL;

    IF NOT FOUND THEN
        INSERT INTO public.users (
            auth_uid, username, password, full_name, phone, email, address, role, active
        )
        VALUES (
            NEW.id,
            v_username,
            NULL,
            v_full_name,
            v_phone,
            NEW.email,
            v_address,
            0,
            TRUE
        )
        ON CONFLICT (auth_uid) DO NOTHING;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_auth_user();

-- 6. Đồng bộ 5 tài khoản mẫu vào auth.users để đăng nhập lấy JWT thật
DO $$
DECLARE
    v_row RECORD;
    v_auth_id UUID;
BEGIN
    FOR v_row IN
        SELECT user_id, username, email, full_name, phone, address
        FROM public.users
        WHERE email IS NOT NULL
          AND auth_uid IS NULL
    LOOP
        SELECT id INTO v_auth_id
        FROM auth.users
        WHERE email = v_row.email
        LIMIT 1;

        IF v_auth_id IS NULL THEN
            v_auth_id := gen_random_uuid();
            INSERT INTO auth.users (
                instance_id,
                id,
                aud,
                role,
                email,
                encrypted_password,
                email_confirmed_at,
                raw_app_meta_data,
                raw_user_meta_data,
                created_at,
                updated_at,
                confirmation_token,
                email_change,
                email_change_token_new,
                recovery_token
            )
            VALUES (
                '00000000-0000-0000-0000-000000000000',
                v_auth_id,
                'authenticated',
                'authenticated',
                v_row.email,
                extensions.crypt('123', extensions.gen_salt('bf')),
                NOW(),
                '{"provider":"email","providers":["email"]}'::jsonb,
                jsonb_build_object(
                    'username', v_row.username,
                    'full_name', v_row.full_name,
                    'phone', COALESCE(v_row.phone, ''),
                    'address', COALESCE(v_row.address, '')
                ),
                NOW(),
                NOW(),
                '',
                '',
                '',
                ''
            );

            INSERT INTO auth.identities (
                id,
                user_id,
                identity_data,
                provider,
                provider_id,
                last_sign_in_at,
                created_at,
                updated_at
            )
            VALUES (
                gen_random_uuid(),
                v_auth_id,
                jsonb_build_object(
                    'sub', v_auth_id::TEXT,
                    'email', v_row.email,
                    'email_verified', true,
                    'phone_verified', false
                ),
                'email',
                v_row.email,
                NOW(),
                NOW(),
                NOW()
            )
            ON CONFLICT DO NOTHING;
        END IF;

        UPDATE public.users
        SET auth_uid = v_auth_id
        WHERE user_id = v_row.user_id;
    END LOOP;
END;
$$;

-- 7. Cập nhật RPC create_order & cancel_order kiểm tra đúng danh tính từ JWT (auth.uid())
CREATE OR REPLACE FUNCTION public.create_order(
    p_user_id INT,
    p_receiver_name TEXT,
    p_receiver_phone TEXT,
    p_shipping_address TEXT,
    p_note TEXT,
    p_payment_method TEXT,
    p_items JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_order_id INT;
    v_subtotal BIGINT := 0;
    v_shipping_fee BIGINT := 0;
    v_total BIGINT := 0;
    v_item JSONB;
    v_grouped RECORD;
    v_size_grouped RECORD;
    v_product RECORD;
    v_qty INT;
    v_size TEXT;
    v_size_stock INT;
    v_new_size_stocks JSONB;
    v_caller_id INT;
BEGIN
    v_caller_id := public.current_user_id();
    IF v_caller_id IS NULL OR (v_caller_id <> p_user_id AND NOT public.is_admin()) THEN
        RAISE EXCEPTION 'Phiên đăng nhập không hợp lệ, vui lòng đăng nhập lại';
    END IF;

    IF p_items IS NULL OR jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Giỏ hàng trống, không thể tạo đơn';
    END IF;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
    LOOP
        v_qty := (v_item->>'quantity')::INT;
        IF v_qty IS NULL OR v_qty <= 0 THEN
            RAISE EXCEPTION 'Số lượng sản phẩm không hợp lệ';
        END IF;
    END LOOP;

    FOR v_grouped IN
        SELECT
            (item->>'product_id')::INT AS product_id,
            SUM((item->>'quantity')::INT)::INT AS total_qty
        FROM jsonb_array_elements(p_items) AS item
        GROUP BY (item->>'product_id')::INT
        ORDER BY (item->>'product_id')::INT
    LOOP
        SELECT product_id, product_name, price, stock, size_stocks, active
        INTO v_product
        FROM public.products
        WHERE product_id = v_grouped.product_id
        FOR UPDATE;

        IF NOT FOUND OR v_product.active = FALSE THEN
            RAISE EXCEPTION 'Sản phẩm không tồn tại hoặc đã ngừng kinh doanh';
        END IF;

        IF v_product.stock < v_grouped.total_qty THEN
            RAISE EXCEPTION 'Sản phẩm "%" chỉ còn % cái trong kho (bạn đang đặt % cái)',
                v_product.product_name, v_product.stock, v_grouped.total_qty;
        END IF;

        v_subtotal := v_subtotal + (v_product.price * v_grouped.total_qty);
    END LOOP;

    FOR v_size_grouped IN
        SELECT
            (item->>'product_id')::INT AS product_id,
            COALESCE(NULLIF(trim(item->>'size'), ''), 'L') AS size,
            SUM((item->>'quantity')::INT)::INT AS total_qty
        FROM jsonb_array_elements(p_items) AS item
        GROUP BY (item->>'product_id')::INT, COALESCE(NULLIF(trim(item->>'size'), ''), 'L')
    LOOP
        SELECT product_name, size_stocks
        INTO v_product
        FROM public.products
        WHERE product_id = v_size_grouped.product_id;

        IF v_product.size_stocks IS NOT NULL AND v_product.size_stocks <> '{}'::jsonb THEN
            v_size_stock := COALESCE((v_product.size_stocks ->> v_size_grouped.size)::INT, 0);
            IF v_size_stock < v_size_grouped.total_qty THEN
                RAISE EXCEPTION 'Sản phẩm "%" size % chỉ còn % cái trong kho',
                    v_product.product_name, v_size_grouped.size, v_size_stock;
            END IF;
        END IF;
    END LOOP;

    IF v_subtotal < 500000 THEN
        v_shipping_fee := 30000;
    END IF;
    v_total := v_subtotal + v_shipping_fee;

    INSERT INTO public.orders (
        user_id, receiver_name, receiver_phone, shipping_address,
        note, total_amount, shipping_fee, payment_method, status
    )
    VALUES (
        p_user_id, p_receiver_name, p_receiver_phone, p_shipping_address,
        p_note, v_total, v_shipping_fee, COALESCE(p_payment_method, 'COD'), 0
    )
    RETURNING order_id INTO v_order_id;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
    LOOP
        v_qty := (v_item->>'quantity')::INT;
        v_size := COALESCE(NULLIF(trim(v_item->>'size'), ''), 'L');

        SELECT price, size_stocks INTO v_product
        FROM public.products
        WHERE product_id = (v_item->>'product_id')::INT;

        INSERT INTO public.order_details (order_id, product_id, size, quantity, unit_price)
        VALUES (v_order_id, (v_item->>'product_id')::INT, v_size, v_qty, v_product.price);

        v_new_size_stocks := COALESCE(v_product.size_stocks, '{}'::jsonb);
        IF v_new_size_stocks <> '{}'::jsonb AND v_new_size_stocks ? v_size THEN
            v_size_stock := GREATEST(0, COALESCE((v_new_size_stocks ->> v_size)::INT, 0) - v_qty);
            v_new_size_stocks := jsonb_set(v_new_size_stocks, ARRAY[v_size], to_jsonb(v_size_stock));
        END IF;

        UPDATE public.products
        SET stock = GREATEST(0, stock - v_qty),
            size_stocks = v_new_size_stocks
        WHERE product_id = (v_item->>'product_id')::INT;
    END LOOP;

    RETURN jsonb_build_object(
        'order_id', v_order_id,
        'subtotal', v_subtotal,
        'shipping_fee', v_shipping_fee,
        'total_amount', v_total,
        'status', 0
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.cancel_order(
    p_order_id INT,
    p_user_id INT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_status INT;
    v_detail RECORD;
    v_caller_id INT;
BEGIN
    v_caller_id := public.current_user_id();
    IF v_caller_id IS NULL OR (v_caller_id <> p_user_id AND NOT public.is_admin()) THEN
        RAISE EXCEPTION 'Bạn không có quyền hủy đơn hàng này';
    END IF;

    SELECT status INTO v_status
    FROM public.orders
    WHERE order_id = p_order_id AND user_id = p_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Không tìm thấy đơn hàng hoặc bạn không có quyền hủy đơn này';
    END IF;

    IF v_status <> 0 THEN
        RAISE EXCEPTION 'Chỉ có thể hủy đơn hàng ở trạng thái Chờ xác nhận';
    END IF;

    UPDATE public.orders
    SET status = 3
    WHERE order_id = p_order_id;

    FOR v_detail IN
        SELECT product_id, size, quantity FROM public.order_details WHERE order_id = p_order_id
    LOOP
        UPDATE public.products
        SET stock = stock + v_detail.quantity,
            size_stocks = CASE
                WHEN size_stocks IS NOT NULL AND size_stocks <> '{}'::jsonb AND size_stocks ? v_detail.size
                THEN jsonb_set(
                    size_stocks,
                    ARRAY[v_detail.size],
                    to_jsonb(COALESCE((size_stocks ->> v_detail.size)::INT, 0) + v_detail.quantity)
                )
                ELSE size_stocks
            END
        WHERE product_id = v_detail.product_id;
    END LOOP;

    RETURN jsonb_build_object('order_id', p_order_id, 'status', 3, 'message', 'Đã hủy đơn hàng');
END;
$$;

-- 8. BẬT ROW LEVEL SECURITY (RLS) CHO TOÀN BỘ 8 BẢNG
ALTER TABLE public.categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_details ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_wishlists ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_reviews ENABLE ROW LEVEL SECURITY;

-- Đảm bảo các view đơn hàng & doanh thu chạy theo quyền người gọi (kế thừa RLS)
-- Riêng view_product_reviews chỉ lộ tên hiển thị (full_name/username), KHÔNG lộ email/SĐT,
-- nên giữ security_invoker = false để khách (anon) & người mua khác xem được đánh giá công khai
ALTER VIEW public.view_order_details SET (security_invoker = true);
ALTER VIEW public.view_daily_revenue SET (security_invoker = true);
ALTER VIEW public.view_product_reviews SET (security_invoker = false);

-- 8.1. categories: Công khai đọc, chỉ Admin được sửa
DROP POLICY IF EXISTS "Categories public read" ON public.categories;
CREATE POLICY "Categories public read"
    ON public.categories FOR SELECT
    USING (TRUE);

DROP POLICY IF EXISTS "Categories admin write" ON public.categories;
CREATE POLICY "Categories admin write"
    ON public.categories FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- 8.2. products: Khách xem sản phẩm đang mở bán, Admin xem và sửa toàn bộ
DROP POLICY IF EXISTS "Products public read" ON public.products;
CREATE POLICY "Products public read"
    ON public.products FOR SELECT
    USING (active = TRUE OR public.is_admin());

DROP POLICY IF EXISTS "Products admin write" ON public.products;
CREATE POLICY "Products admin write"
    ON public.products FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- 8.3. users: Chỉ đọc/sửa hồ sơ của chính mình, hoặc Admin quản lý toàn bộ
DROP POLICY IF EXISTS "Users read own or admin" ON public.users;
CREATE POLICY "Users read own or admin"
    ON public.users FOR SELECT
    TO authenticated
    USING (auth_uid = auth.uid() OR public.is_admin());

DROP POLICY IF EXISTS "Users update own or admin" ON public.users;
CREATE POLICY "Users update own or admin"
    ON public.users FOR UPDATE
    TO authenticated
    USING (auth_uid = auth.uid() OR public.is_admin())
    WITH CHECK (auth_uid = auth.uid() OR public.is_admin());

-- 8.4. orders: Chỉ xem đơn của mình hoặc Admin; chỉ Admin cập nhật trạng thái đơn
DROP POLICY IF EXISTS "Orders read own or admin" ON public.orders;
CREATE POLICY "Orders read own or admin"
    ON public.orders FOR SELECT
    TO authenticated
    USING (user_id = public.current_user_id() OR public.is_admin());

DROP POLICY IF EXISTS "Orders admin update" ON public.orders;
CREATE POLICY "Orders admin update"
    ON public.orders FOR UPDATE
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- 8.5. order_details: Chỉ xem chi tiết đơn của mình hoặc Admin
DROP POLICY IF EXISTS "Order details read own or admin" ON public.order_details;
CREATE POLICY "Order details read own or admin"
    ON public.order_details FOR SELECT
    TO authenticated
    USING (
        public.is_admin()
        OR EXISTS (
            SELECT 1 FROM public.orders o
            WHERE o.order_id = order_details.order_id
              AND o.user_id = public.current_user_id()
        )
    );

-- 8.6. user_wishlists: Chỉ đọc/ghi danh sách yêu thích của chính mình
DROP POLICY IF EXISTS "Wishlist own access" ON public.user_wishlists;
CREATE POLICY "Wishlist own access"
    ON public.user_wishlists FOR ALL
    TO authenticated
    USING (user_id = public.current_user_id())
    WITH CHECK (user_id = public.current_user_id());

-- 8.7. user_cart_items: Chỉ đọc/ghi giỏ hàng của chính mình
DROP POLICY IF EXISTS "Cart own access" ON public.user_cart_items;
CREATE POLICY "Cart own access"
    ON public.user_cart_items FOR ALL
    TO authenticated
    USING (user_id = public.current_user_id())
    WITH CHECK (user_id = public.current_user_id());

-- 8.8. product_reviews: Công khai đọc; chỉ người đã mua và hoàn thành đơn (status = 2) mới được đánh giá
DROP POLICY IF EXISTS "Reviews public read" ON public.product_reviews;
CREATE POLICY "Reviews public read"
    ON public.product_reviews FOR SELECT
    USING (TRUE);

DROP POLICY IF EXISTS "Reviews verified buyer write" ON public.product_reviews;
CREATE POLICY "Reviews verified buyer write"
    ON public.product_reviews FOR INSERT
    TO authenticated
    WITH CHECK (
        user_id = public.current_user_id()
        AND EXISTS (
            SELECT 1
            FROM public.orders o
            JOIN public.order_details od ON od.order_id = o.order_id
            WHERE o.order_id = product_reviews.order_id
              AND o.user_id = public.current_user_id()
              AND o.status = 2
              AND od.product_id = product_reviews.product_id
        )
    );

DROP POLICY IF EXISTS "Reviews own update" ON public.product_reviews;
CREATE POLICY "Reviews own update"
    ON public.product_reviews FOR UPDATE
    TO authenticated
    USING (user_id = public.current_user_id())
    WITH CHECK (user_id = public.current_user_id());

DROP POLICY IF EXISTS "Reviews admin delete" ON public.product_reviews;
CREATE POLICY "Reviews admin delete"
    ON public.product_reviews FOR DELETE
    TO authenticated
    USING (public.is_admin());

-- 9. Phân quyền tối thiểu theo role anon / authenticated
REVOKE ALL ON public.users FROM anon;
REVOKE ALL ON public.orders FROM anon;
REVOKE ALL ON public.order_details FROM anon;
REVOKE ALL ON public.user_wishlists FROM anon;
REVOKE ALL ON public.user_cart_items FROM anon;

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.categories, public.products, public.product_reviews, public.view_product_reviews TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated;

GRANT EXECUTE ON FUNCTION public.resolve_login_email(TEXT) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_order(INT, TEXT, TEXT, TEXT, TEXT, TEXT, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_order(INT, INT) TO authenticated;

-- 10. Siết quyền Storage bucket 'products': công khai xem ảnh, chỉ Admin mới upload/sửa/xoá
DROP POLICY IF EXISTS "Allow upload products images" ON storage.objects;
CREATE POLICY "Allow upload products images"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (bucket_id = 'products' AND public.is_admin());

DROP POLICY IF EXISTS "Allow update products images" ON storage.objects;
CREATE POLICY "Allow update products images"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (bucket_id = 'products' AND public.is_admin());

DROP POLICY IF EXISTS "Allow delete products images" ON storage.objects;
CREATE POLICY "Allow delete products images"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (bucket_id = 'products' AND public.is_admin());

-- Làm mới Schema Cache của PostgREST ngay sau khi tạo hàm RPC mới
NOTIFY pgrst, 'reload schema';

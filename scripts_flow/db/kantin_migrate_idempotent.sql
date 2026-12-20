CREATE TABLE IF NOT EXISTS __kantin_migrations (
    "MigrationId" character varying(150) NOT NULL,
    "ProductVersion" character varying(32) NOT NULL,
    CONSTRAINT "PK___kantin_migrations" PRIMARY KEY ("MigrationId")
);

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE lokasi (
        "Id" uuid NOT NULL,
        "NamaLokasi" character varying(100) NOT NULL,
        "Alamat" character varying(255),
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_lokasi" PRIMARY KEY ("Id")
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE meja (
        "Id" uuid NOT NULL,
        "LokasiId" uuid NOT NULL,
        "NomorMeja" character varying(10) NOT NULL,
        "KodeQr" character varying(20) NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_meja" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_meja_lokasi_LokasiId" FOREIGN KEY ("LokasiId") REFERENCES lokasi ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE tenant (
        "Id" uuid NOT NULL,
        "LokasiId" uuid NOT NULL,
        "NamaTenant" character varying(100) NOT NULL,
        "Status" character varying(20) NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_tenant" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_tenant_lokasi_LokasiId" FOREIGN KEY ("LokasiId") REFERENCES lokasi ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE menu (
        "Id" uuid NOT NULL,
        "TenantId" uuid NOT NULL,
        "NamaMenu" character varying(100) NOT NULL,
        "Deskripsi" text,
        "Harga" integer NOT NULL,
        "Kategori" character varying(50),
        "Status" character varying(20) NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_menu" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_menu_tenant_TenantId" FOREIGN KEY ("TenantId") REFERENCES tenant ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE pesanan (
        "Id" uuid NOT NULL,
        "NomorPesanan" character varying(30) NOT NULL,
        "MejaId" uuid,
        "TenantId" uuid NOT NULL,
        "TanggalPesanan" timestamp with time zone NOT NULL,
        "TipePenyajian" character varying(20) NOT NULL,
        "MetodeAmbil" character varying(20) NOT NULL,
        "StatusPesanan" character varying(30) NOT NULL,
        "BiayaLayanan" integer NOT NULL,
        "TotalHarga" integer NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_pesanan" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_pesanan_meja_MejaId" FOREIGN KEY ("MejaId") REFERENCES meja ("Id") ON DELETE SET NULL,
        CONSTRAINT "FK_pesanan_tenant_TenantId" FOREIGN KEY ("TenantId") REFERENCES tenant ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE detail_pesanan (
        "Id" uuid NOT NULL,
        "PesananId" uuid NOT NULL,
        "MenuId" uuid NOT NULL,
        "Jumlah" integer NOT NULL,
        "HargaSatuan" integer NOT NULL,
        "Subtotal" integer NOT NULL,
        "Catatan" character varying(255),
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_detail_pesanan" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_detail_pesanan_menu_MenuId" FOREIGN KEY ("MenuId") REFERENCES menu ("Id") ON DELETE RESTRICT,
        CONSTRAINT "FK_detail_pesanan_pesanan_PesananId" FOREIGN KEY ("PesananId") REFERENCES pesanan ("Id") ON DELETE CASCADE
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE TABLE pembayaran (
        "Id" uuid NOT NULL,
        "PesananId" uuid NOT NULL,
        "MetodePembayaran" character varying(30) NOT NULL,
        "Provider" character varying(30) NOT NULL,
        "ProviderPaymentId" character varying(64),
        "TotalBayar" integer NOT NULL,
        "StatusPembayaran" character varying(20) NOT NULL,
        "PaymentLinkUrl" text,
        "WaktuPembayaran" timestamp with time zone,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_pembayaran" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_pembayaran_pesanan_PesananId" FOREIGN KEY ("PesananId") REFERENCES pesanan ("Id") ON DELETE CASCADE
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_detail_pesanan_MenuId" ON detail_pesanan ("MenuId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_detail_pesanan_PesananId" ON detail_pesanan ("PesananId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE UNIQUE INDEX "IX_meja_KodeQr" ON meja ("KodeQr");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE UNIQUE INDEX "IX_meja_LokasiId_NomorMeja" ON meja ("LokasiId", "NomorMeja");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_menu_TenantId" ON menu ("TenantId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE UNIQUE INDEX "IX_pembayaran_PesananId" ON pembayaran ("PesananId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_pembayaran_ProviderPaymentId" ON pembayaran ("ProviderPaymentId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_pesanan_MejaId" ON pesanan ("MejaId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE UNIQUE INDEX "IX_pesanan_NomorPesanan" ON pesanan ("NomorPesanan");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_pesanan_TenantId_StatusPesanan" ON pesanan ("TenantId", "StatusPesanan");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    CREATE INDEX "IX_tenant_LokasiId" ON tenant ("LokasiId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130150635_AddKantinDomain') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261130150635_AddKantinDomain', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130154448_AddSellerAccount') THEN
    CREATE TABLE penjual (
        "Id" uuid NOT NULL,
        "Username" character varying(50) NOT NULL,
        "PasswordHash" character varying(255) NOT NULL,
        "TenantId" uuid NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_penjual" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_penjual_tenant_TenantId" FOREIGN KEY ("TenantId") REFERENCES tenant ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130154448_AddSellerAccount') THEN
    CREATE UNIQUE INDEX "IX_penjual_TenantId" ON penjual ("TenantId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130154448_AddSellerAccount') THEN
    CREATE UNIQUE INDEX "IX_penjual_Username" ON penjual ("Username");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261130154448_AddSellerAccount') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261130154448_AddSellerAccount', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205044550_AddPemilikKantin') THEN
    CREATE TABLE pemilik_kantin (
        "Id" uuid NOT NULL,
        "Username" character varying(50) NOT NULL,
        "PasswordHash" character varying(255) NOT NULL,
        "LokasiId" uuid NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_pemilik_kantin" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_pemilik_kantin_lokasi_LokasiId" FOREIGN KEY ("LokasiId") REFERENCES lokasi ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205044550_AddPemilikKantin') THEN
    CREATE INDEX "IX_pemilik_kantin_LokasiId" ON pemilik_kantin ("LokasiId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205044550_AddPemilikKantin') THEN
    CREATE UNIQUE INDEX "IX_pemilik_kantin_Username" ON pemilik_kantin ("Username");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205044550_AddPemilikKantin') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205044550_AddPemilikKantin', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    ALTER TABLE pemilik_kantin DROP CONSTRAINT "FK_pemilik_kantin_lokasi_LokasiId";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    DROP INDEX "IX_pemilik_kantin_LokasiId";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    ALTER TABLE pemilik_kantin DROP COLUMN "LokasiId";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    ALTER TABLE pemilik_kantin ADD "NamaPemilik" character varying(100) NOT NULL DEFAULT '';
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    CREATE TABLE pemilik_lokasi (
        "Id" uuid NOT NULL,
        "PemilikKantinId" uuid NOT NULL,
        "LokasiId" uuid NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_pemilik_lokasi" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_pemilik_lokasi_lokasi_LokasiId" FOREIGN KEY ("LokasiId") REFERENCES lokasi ("Id") ON DELETE RESTRICT,
        CONSTRAINT "FK_pemilik_lokasi_pemilik_kantin_PemilikKantinId" FOREIGN KEY ("PemilikKantinId") REFERENCES pemilik_kantin ("Id") ON DELETE CASCADE
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    CREATE INDEX "IX_pemilik_lokasi_LokasiId" ON pemilik_lokasi ("LokasiId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    CREATE UNIQUE INDEX "IX_pemilik_lokasi_PemilikKantinId_LokasiId" ON pemilik_lokasi ("PemilikKantinId", "LokasiId");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205050551_OwnerMultiLokasi') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205050551_OwnerMultiLokasi', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205062403_CloudscribeOwnerAuth') THEN
    ALTER TABLE pemilik_lokasi DROP CONSTRAINT "FK_pemilik_lokasi_pemilik_kantin_PemilikKantinId";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205062403_CloudscribeOwnerAuth') THEN
    DROP TABLE pemilik_kantin;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205062403_CloudscribeOwnerAuth') THEN
    ALTER TABLE pemilik_lokasi RENAME COLUMN "PemilikKantinId" TO "PemilikUserGuid";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205062403_CloudscribeOwnerAuth') THEN
    ALTER INDEX "IX_pemilik_lokasi_PemilikKantinId_LokasiId" RENAME TO "IX_pemilik_lokasi_PemilikUserGuid_LokasiId";
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205062403_CloudscribeOwnerAuth') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205062403_CloudscribeOwnerAuth', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205081549_KunjunganPengunjung') THEN
    CREATE TABLE kunjungan (
        "Id" uuid NOT NULL,
        "LokasiId" uuid NOT NULL,
        "Tanggal" date NOT NULL,
        "JumlahPengunjung" integer NOT NULL,
        "CreatedAt" timestamp with time zone NOT NULL,
        "UpdatedAt" timestamp with time zone NOT NULL,
        CONSTRAINT "PK_kunjungan" PRIMARY KEY ("Id"),
        CONSTRAINT "FK_kunjungan_lokasi_LokasiId" FOREIGN KEY ("LokasiId") REFERENCES lokasi ("Id") ON DELETE RESTRICT
    );
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205081549_KunjunganPengunjung') THEN
    CREATE UNIQUE INDEX "IX_kunjungan_LokasiId_Tanggal" ON kunjungan ("LokasiId", "Tanggal");
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205081549_KunjunganPengunjung') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205081549_KunjunganPengunjung', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205085746_KantinUtamaFlag') THEN
    ALTER TABLE lokasi ADD "IsUtama" boolean NOT NULL DEFAULT FALSE;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205085746_KantinUtamaFlag') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205085746_KantinUtamaFlag', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205091706_KapasitasMeja') THEN
    ALTER TABLE meja ADD "Kapasitas" integer NOT NULL DEFAULT 4;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205091706_KapasitasMeja') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205091706_KapasitasMeja', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205092526_MejaAktif') THEN
    ALTER TABLE meja ADD "Aktif" boolean NOT NULL DEFAULT TRUE;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205092526_MejaAktif') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205092526_MejaAktif', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205093005_MejaSoftDelete') THEN
    ALTER TABLE meja ADD "DeletedAt" timestamp with time zone;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205093005_MejaSoftDelete') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205093005_MejaSoftDelete', '10.0.0');
    END IF;
END $EF$;
COMMIT;

START TRANSACTION;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205104720_TenantDetailSoftDelete') THEN
    ALTER TABLE tenant ADD "DeletedAt" timestamp with time zone;
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205104720_TenantDetailSoftDelete') THEN
    ALTER TABLE tenant ADD "Kategori" character varying(50) NOT NULL DEFAULT '';
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205104720_TenantDetailSoftDelete') THEN
    ALTER TABLE tenant ADD "NamaPemilik" character varying(100) NOT NULL DEFAULT '';
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205104720_TenantDetailSoftDelete') THEN
    ALTER TABLE tenant ADD "Telepon" character varying(20) NOT NULL DEFAULT '';
    END IF;
END $EF$;

DO $EF$
BEGIN
    IF NOT EXISTS(SELECT 1 FROM __kantin_migrations WHERE "MigrationId" = '20261205104720_TenantDetailSoftDelete') THEN
    INSERT INTO __kantin_migrations ("MigrationId", "ProductVersion")
    VALUES ('20261205104720_TenantDetailSoftDelete', '10.0.0');
    END IF;
END $EF$;
COMMIT;


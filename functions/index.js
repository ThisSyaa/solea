const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { initializeApp } = require("firebase-admin/app");
const {
  getFirestore,
  FieldValue,
  Timestamp,
} = require("firebase-admin/firestore");

initializeApp();

const db = getFirestore();

const SHIPPING_COST = 15000;
const MAX_ORDER_ITEMS = 30;

function fail(message, code = "invalid-argument") {
  throw new HttpsError(code, message);
}

function toInteger(value) {
  return Number.isInteger(value) ? value : null;
}

exports.createOrder = onCall(async (request) => {
  // 1. Validasi akun
  if (!request.auth) {
    fail("Silakan login terlebih dahulu.", "unauthenticated");
  }

  if (request.auth.token.email_verified !== true) {
    fail("Verifikasi email terlebih dahulu.", "permission-denied");
  }

  const uid = request.auth.uid;
  const data = request.data || {};

  // 2. Validasi data penerima
  const customerName = String(data.customerName || "").trim();
  const phone = String(data.phone || "").trim();
  const address = String(data.address || "").trim();
  const paymentMethod = String(data.paymentMethod || "").trim();

  if (customerName.length < 3) {
    fail("Nama penerima minimal 3 karakter.");
  }

  if (phone.replace(/\D/g, "").length < 8) {
    fail("Nomor HP belum valid.");
  }

  if (address.length < 10) {
    fail("Alamat lengkap minimal 10 karakter.");
  }

  if (!["Transfer Bank", "E-Wallet"].includes(paymentMethod)) {
    fail("Metode pembayaran tidak valid.");
  }

  // 3. Validasi keranjang
  const requestedItems = data.items;

  if (!Array.isArray(requestedItems) ||
      requestedItems.length === 0 ||
      requestedItems.length > MAX_ORDER_ITEMS) {
    fail("Data keranjang tidak valid.");
  }

  const normalizedItems = requestedItems.map((item) => {
    const name = String(item.name || "").trim();
    const size = toInteger(item.size);
    const quantity = toInteger(item.quantity);

    if (!name || name.length > 150) {
      fail("Nama produk tidak valid.");
    }

    if (size === null || size < 1) {
      fail("Ukuran produk tidak valid.");
    }

    if (quantity === null || quantity < 1 || quantity > 20) {
      fail("Jumlah produk tidak valid.");
    }

    return { name, size, quantity };
  });

  // 4. Persiapkan pencarian produk berdasarkan nama
  const uniqueNames = [
    ...new Set(normalizedItems.map((item) => item.name)),
  ];

  const productQueries = uniqueNames.map((name) =>
    db.collection("products")
      .where("name", "==", name)
      .limit(2)
  );

  const voucherCode = String(data.voucherCode || "")
    .trim()
    .toUpperCase();

  if (voucherCode &&
      !/^[A-Z0-9_-]{3,30}$/.test(voucherCode)) {
    fail("Format kode voucher tidak valid.");
  }

  const orderRef = db
    .collection("users")
    .doc(uid)
    .collection("orders")
    .doc();

  // 5. Transaksi Firestore
  try {
    const result = await db.runTransaction(async (transaction) => {
      // Semua pembacaan dilakukan sebelum penulisan.
      const productSnapshots = await Promise.all(
        productQueries.map((query) => transaction.get(query))
      );

      const productsByName = new Map();

      productSnapshots.forEach((snapshot, index) => {
        if (snapshot.empty) {
          fail(`Produk ${uniqueNames[index]} tidak ditemukan.`);
        }

        if (snapshot.size > 1) {
          fail(
            `Nama produk ${uniqueNames[index]} terduplikasi di Firestore.`
          );
        }

        const document = snapshot.docs[0];
        productsByName.set(uniqueNames[index], document.data());
      });

      let voucherSnapshot = null;
      let voucherData = null;

      if (voucherCode) {
        const voucherRef = db.collection("vouchers").doc(voucherCode);
        voucherSnapshot = await transaction.get(voucherRef);

        if (!voucherSnapshot.exists) {
          fail("Kode voucher tidak ditemukan.");
        }

        voucherData = voucherSnapshot.data();
      }

      // 6. Hitung subtotal berdasarkan harga Firestore
      const orderItems = [];
      let subtotal = 0;

      for (const item of normalizedItems) {
        const product = productsByName.get(item.name);

        const price = toInteger(product.price);

        if (price === null || price < 0) {
          fail(`Harga produk ${item.name} tidak valid.`);
        }

        if (String(product.name || "") !== item.name) {
          fail("Data nama produk tidak cocok.");
        }

        const sizes = Array.isArray(product.sizes)
          ? product.sizes
          : [];

        if (!sizes.some((value) => Number(value) === item.size)) {
          fail(`Ukuran ${item.size} tidak tersedia untuk ${item.name}.`);
        }

        const itemSubtotal = price * item.quantity;

        if (!Number.isSafeInteger(itemSubtotal)) {
          fail("Perhitungan harga produk tidak valid.");
        }

        subtotal += itemSubtotal;

        orderItems.push({
          product: {
            name: String(product.name),
            category: String(product.category || ""),
            price,
            imageUrl: String(product.imageUrl || ""),
            rating: Number(product.rating || 0),
            description: String(product.description || ""),
            sizes,
          },
          size: item.size,
          quantity: item.quantity,
          subtotal: itemSubtotal,
        });
      }

      if (!Number.isSafeInteger(subtotal) || subtotal <= 0) {
        fail("Total belanja tidak valid.");
      }

      // 7. Validasi voucher
      let discountAmount = 0;

      if (voucherData) {
        const startAt = voucherData.startAt;
        const endAt = voucherData.endAt;

        const startDate = startAt instanceof Timestamp
          ? startAt.toDate()
          : null;

        const endDate = endAt instanceof Timestamp
          ? endAt.toDate()
          : null;

        if (voucherData.code !== voucherCode ||
            voucherData.isActive !== true) {
          fail("Voucher tidak aktif atau tidak valid.");
        }

        const now = new Date();

        if (!startDate || !endDate ||
            now < startDate || now > endDate) {
          fail("Voucher belum berlaku atau sudah kedaluwarsa.");
        }

        const usageLimit = toInteger(voucherData.usageLimit);
        const usedCount = toInteger(voucherData.usedCount);
        const discountValue = toInteger(voucherData.discountValue);

        if (usageLimit === null ||
            usedCount === null ||
            discountValue === null ||
            usageLimit < 1 ||
            usedCount < 0 ||
            usedCount >= usageLimit) {
          fail("Kuota voucher habis atau tidak valid.");
        }

        if (voucherData.discountType === "percentage") {
          if (discountValue < 1 || discountValue > 100) {
            fail("Nilai diskon tidak valid.");
          }

          discountAmount = Math.max(
            1,
            Math.round(subtotal * discountValue / 100)
          );
        } else if (voucherData.discountType === "fixed") {
          if (discountValue < 1) {
            fail("Nilai diskon tidak valid.");
          }

          discountAmount = Math.min(discountValue, subtotal);
        } else {
          fail("Jenis diskon voucher tidak dikenal.");
        }
      }

      // 8. Hitung total
      const total = subtotal + SHIPPING_COST - discountAmount;

      if (!Number.isSafeInteger(total) || total < 0) {
        fail("Total pesanan tidak valid.");
      }

      // 9. Simpan pesanan
      const orderData = {
        id: orderRef.id,
        uid,
        items: orderItems,
        subtotal,
        shippingCost: SHIPPING_COST,
        voucherCode: voucherCode || "",
        discountAmount,
        total,
        customerName,
        phone,
        address,
        paymentMethod,
        status: "Diproses",
        createdAt: FieldValue.serverTimestamp(),
      };

      transaction.create(orderRef, orderData);

      // 10. Tambah penggunaan voucher secara atomik
      if (voucherSnapshot) {
        transaction.update(voucherSnapshot.ref, {
          usedCount: FieldValue.increment(1),
          updatedAt: FieldValue.serverTimestamp(),
        });
      }

      return {
        orderId: orderRef.id,
        subtotal,
        shippingCost: SHIPPING_COST,
        voucherCode: voucherCode || "",
        discountAmount,
        total,
      };
    });

    return {
      success: true,
      ...result,
    };
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }

    console.error("createOrder error:", error);

    throw new HttpsError(
      "internal",
      "Terjadi kesalahan saat membuat pesanan."
    );
  }
});

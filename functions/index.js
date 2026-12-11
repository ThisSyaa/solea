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
  if (Number.isInteger(value)) return value;
  if (typeof value === "number" && Number.isFinite(value)) {
    return Math.trunc(value);
  }
  return null;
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

  if (
    !Array.isArray(requestedItems) ||
    requestedItems.length === 0 ||
    requestedItems.length > MAX_ORDER_ITEMS
  ) {
    fail("Data keranjang tidak valid.");
  }

  const normalizedItems = requestedItems.map((item) => {
    const id = String(item.id || "").trim();
    const name = String(item.name || "").trim();
    const size = toInteger(item.size);
    const quantity = toInteger(item.quantity);

    if (!id && (!name || name.length > 150)) {
      fail("Identitas produk tidak valid.");
    }

    if (size === null || size < 1) {
      fail("Ukuran produk tidak valid.");
    }

    if (quantity === null || quantity < 1 || quantity > 20) {
      fail("Jumlah produk tidak valid.");
    }

    return { id, name, size, quantity };
  });

  const voucherCode = String(data.voucherCode || "")
    .trim()
    .toUpperCase();

  if (voucherCode && !/^[A-Z0-9_-]{3,30}$/.test(voucherCode)) {
    fail("Format kode voucher tidak valid.");
  }

  const orderRef = db
    .collection("users")
    .doc(uid)
    .collection("orders")
    .doc(`SL-${Date.now()}${Math.floor(Math.random() * 1000)}`);

  // 4. Transaksi Firestore (harga, stok, dan voucher diproses atomik di server)
  try {
    const result = await db.runTransaction(async (transaction) => {
      // Kumpulkan target referensi/query unik sebelum menulis
      const uniqueIds = [
        ...new Set(
          normalizedItems.filter((i) => i.id).map((i) => i.id)
        ),
      ];
      const uniqueFallbackNames = [
        ...new Set(
          normalizedItems.filter((i) => !i.id && i.name).map((i) => i.name)
        ),
      ];

      const idRefs = uniqueIds.map((id) => db.collection("products").doc(id));
      const nameQueries = uniqueFallbackNames.map((name) =>
        db.collection("products").where("name", "==", name).limit(2)
      );

      const [idSnapshots, nameSnapshots] = await Promise.all([
        Promise.all(idRefs.map((ref) => transaction.get(ref))),
        Promise.all(nameQueries.map((q) => transaction.get(q))),
      ]);

      const productDocById = new Map();
      const productDocByName = new Map();

      idSnapshots.forEach((snap, idx) => {
        if (!snap.exists) {
          fail(`Produk dengan ID ${uniqueIds[idx]} tidak ditemukan.`);
        }
        productDocById.set(snap.id, snap);
      });

      nameSnapshots.forEach((snap, idx) => {
        const targetName = uniqueFallbackNames[idx];
        if (snap.empty) {
          fail(`Produk ${targetName} tidak ditemukan.`);
        }
        if (snap.size > 1) {
          fail(`Nama produk ${targetName} terduplikasi di Firestore.`);
        }
        productDocByName.set(targetName, snap.docs[0]);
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

      // 5. Validasi item, stok, dan hitung subtotal berdasarkan data Firestore
      const orderItems = [];
      const requestedQtyByDocId = new Map();
      const docSnapById = new Map();
      let subtotal = 0;

      for (const item of normalizedItems) {
        const docSnap = item.id
          ? productDocById.get(item.id)
          : productDocByName.get(item.name);

        if (!docSnap) {
          fail(`Produk ${item.name || item.id} tidak ditemukan.`);
        }

        const product = docSnap.data();
        const price = toInteger(product.price);

        if (price === null || price < 0) {
          fail(`Harga produk ${product.name || item.name} tidak valid.`);
        }

        const sizes = Array.isArray(product.sizes) ? product.sizes : [];
        if (!sizes.some((value) => Number(value) === item.size)) {
          fail(
            `Ukuran ${item.size} tidak tersedia untuk ${product.name || item.name}.`
          );
        }

        const itemSubtotal = price * item.quantity;
        if (!Number.isSafeInteger(itemSubtotal)) {
          fail("Perhitungan harga produk tidak valid.");
        }

        subtotal += itemSubtotal;
        docSnapById.set(docSnap.id, docSnap);
        requestedQtyByDocId.set(
          docSnap.id,
          (requestedQtyByDocId.get(docSnap.id) || 0) + item.quantity
        );

        orderItems.push({
          product: {
            id: docSnap.id,
            name: String(product.name || item.name),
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

      // 6. Validasi stok per dokumen produk (termasuk jika ada multi-ukuran)
      const nextStockByDocId = new Map();

      for (const [docId, requestedQty] of requestedQtyByDocId.entries()) {
        const docSnap = docSnapById.get(docId);
        const product = docSnap.data();
        const productName = String(product.name || docId);
        const parsedStock = toInteger(product.stock);
        const currentStock =
          product.stock !== undefined && product.stock !== null && parsedStock !== null
            ? parsedStock
            : 20;

        if (currentStock <= 0) {
          fail(`Stok "${productName}" sudah habis.`);
        }

        if (currentStock < requestedQty) {
          fail(
            `Stok "${productName}" tidak mencukupi (tersisa ${currentStock}).`
          );
        }

        nextStockByDocId.set(docId, currentStock - requestedQty);
      }

      // 7. Validasi voucher
      let discountAmount = 0;

      if (voucherData) {
        const startAt = voucherData.startAt;
        const endAt = voucherData.endAt;

        const startDate = startAt instanceof Timestamp ? startAt.toDate() : null;
        const endDate = endAt instanceof Timestamp ? endAt.toDate() : null;

        if (voucherData.code !== voucherCode || voucherData.isActive !== true) {
          fail("Voucher tidak aktif atau tidak valid.");
        }

        const now = new Date();
        if (!startDate || !endDate || now < startDate || now > endDate) {
          fail("Voucher belum berlaku atau sudah kedaluwarsa.");
        }

        const usageLimit = toInteger(voucherData.usageLimit);
        const usedCount = toInteger(voucherData.usedCount);
        const discountValue = toInteger(voucherData.discountValue);

        if (
          usageLimit === null ||
          usedCount === null ||
          discountValue === null ||
          usageLimit < 1 ||
          usedCount < 0 ||
          usedCount >= usageLimit
        ) {
          fail("Kuota voucher habis atau tidak valid.");
        }

        if (voucherData.discountType === "percentage") {
          if (discountValue < 1 || discountValue > 100) {
            fail("Nilai diskon tidak valid.");
          }
          discountAmount = Math.max(
            1,
            Math.round((subtotal * discountValue) / 100)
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

      // 8. Hitung total akhir
      const total = subtotal + SHIPPING_COST - discountAmount;

      if (!Number.isSafeInteger(total) || total < 0) {
        fail("Total pesanan tidak valid.");
      }

      // 9. Simpan pesanan, kurangi stok produk, dan perbarui kuota voucher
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

      for (const [docId, nextStock] of nextStockByDocId.entries()) {
        transaction.update(docSnapById.get(docId).ref, {
          stock: nextStock,
          updatedAt: FieldValue.serverTimestamp(),
        });
      }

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
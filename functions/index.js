// Firebase Cloud Functions for Payment Processing
const {onRequest} = require("firebase-functions/v2/https");
// const {onDocumentUpdated} = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const stripeKey = require("stripe")(process.env.STRIPE_SECRET_KEY);

admin.initializeApp();

/**
 * Create Stripe Payment Intent
 * This endpoint is called by your Flutter app to securely create payments
 *
 * POST /createPaymentIntent
 * Body: { amount: 1500, currency: "usd" }
 * Returns: { clientSecret: "pi_xxx_secret_xxx" }
 */
exports.createPaymentIntent = onRequest(async (req, res) => {
  // Allow CORS (so your Flutter app can call this)
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type");

  // Handle preflight requests
  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return;
  }

  // Only allow POST requests
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  try {
    const {amount, currency} = req.body;

    // Validate input
    if (!amount || amount <= 0) {
      res.status(400).json({error: "Invalid amount"});
      return;
    }

    // Create payment intent with Stripe
    const paymentIntent = await stripe.paymentIntents.create({
      amount: amount, // in cents (e.g., 1500 = $15.00)
      currency: currency || "usd",
      automatic_payment_methods: {
        enabled: true,
      },
    });

    // Return the client secret to your app
    res.json({
      clientSecret: paymentIntent.client_secret,
    });
  } catch (error) {
    console.error("Error creating payment intent:", error);
    res.status(500).json({
      error: error.message || "Failed to create payment intent",
    });
  }
});

/**
 * Reset Password - Only for registered emails
 * Checks Firestore first, then sends reset email if email exists
 *
 * POST /resetPassword
 * Body: { email: "user@example.com" }
 * Returns: { success: true } or { error: "No account found..." }
 */
exports.resetPassword = onRequest(async (req, res) => {
  // Allow CORS
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type");

  // Handle preflight requests
  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return;
  }

  // Only allow POST requests
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  try {
    const {email} = req.body;

    // Validate input
    if (!email || typeof email !== "string") {
      res.status(400).json({error: "Invalid email address"});
      return;
    }

    // Check if email exists in Firestore users collection
    const usersSnapshot = await admin.firestore()
        .collection("users")
        .where("email", "==", email)
        .limit(1)
        .get();

    if (usersSnapshot.empty) {
      res.status(404).json({
        error: "No account found with this email address. " +
            "Please sign up first.",
      });
      return;
    }

    // Email exists in Firestore, now check Firebase Auth
    const userDoc = usersSnapshot.docs[0];
    const userId = userDoc.id;

    // Get the user from Firebase Auth
    let firebaseUser;
    try {
      firebaseUser = await admin.auth().getUser(userId);
    } catch (authError) {
      // Try to find by email if UID doesn't work
      try {
        firebaseUser = await admin.auth().getUserByEmail(email);
      } catch (emailError) {
        res.status(404).json({
          error: "No account found with this email address. " +
              "Please sign up first.",
        });
        return;
      }
    }

    // Check if user has email/password provider (can reset password)
    const hasPasswordProvider = firebaseUser.providerData.some(
        (provider) => provider.providerId === "password",
    );

    if (!hasPasswordProvider) {
      res.status(400).json({
        error: "This account was created with social login " +
            "(Google/Facebook/Apple). Please use that method to sign in.",
      });
      return;
    }

    // User has email/password, generate reset link
    // Note: generatePasswordResetLink creates the link but doesn't send email
    // The client will call sendPasswordResetEmail after this verification
    // This ensures only registered emails can request password reset

    res.json({
      success: true,
      message: "Email verified. Password reset link will be sent.",
    });
  } catch (error) {
    console.error("Error in resetPassword:", error);
    res.status(500).json({
      error: error.message || "Failed to process password reset",
    });
  }
});

/**
 * Create SetupIntent for saving payment methods
 * This endpoint is called by your Flutter app to securely save payment methods
 *
 * POST /createSetupIntent
 * Body: { userId: "user123" }
 * Returns: { clientSecret: "seti_xxx_secret_xxx", customerId: "cus_xxx" }
 */
exports.createSetupIntent = onRequest(async (req, res) => {
  // Allow CORS
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type");

  // Handle preflight requests
  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return;
  }

  // Only allow POST requests
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  try {
    const {userId} = req.body;

    if (!userId || typeof userId !== "string") {
      res.status(400).json({error: "userId is required"});
      return;
    }

    // Get or create Stripe Customer
    let customerId;
    const userDoc = await admin.firestore()
        .collection("users")
        .doc(userId)
        .get();

    if (userDoc.exists && userDoc.data().stripeCustomerId) {
      customerId = userDoc.data().stripeCustomerId;
      console.log(`Using existing Stripe customer: ${customerId}`);
    } else {
      // Create new Stripe customer
      const userData = userDoc.exists ? userDoc.data() : {};
      const customer = await stripe.customers.create({
        email: userData.email || undefined,
        metadata: {userId: userId},
      });
      customerId = customer.id;

      // Save customer ID to user document
      await admin.firestore()
          .collection("users")
          .doc(userId)
          .set(
              {
                stripeCustomerId: customerId,
              },
              {merge: true},
          );

      console.log(`Created new Stripe customer: ${customerId}`);
    }

    // Create SetupIntent
    const setupIntent = await stripe.setupIntents.create({
      customer: customerId,
      payment_method_types: ["card"],
    });

    res.json({
      clientSecret: setupIntent.client_secret,
      customerId: customerId,
    });
  } catch (error) {
    console.error("Error creating SetupIntent:", error);
    res.status(500).json({
      error: error.message || "Failed to create SetupIntent",
    });
  }
});

/**
 * Create Payment Intent with saved payment method
 * This endpoint is called when using a saved payment method
 *
 * POST /createPaymentIntentWithMethod
 * Body: { amount: 1500, currency: "usd",
 *         paymentMethodId: "pm_xxx", customerId: "cus_xxx" }
 * Returns: { clientSecret: "pi_xxx_secret_xxx" }
 */
exports.createPaymentIntentWithMethod = onRequest(async (req, res) => {
  // Allow CORS
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type");

  // Handle preflight requests
  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return;
  }

  // Only allow POST requests
  if (req.method !== "POST") {
    res.status(405).send("Method Not Allowed");
    return;
  }

  try {
    const {amount, currency, paymentMethodId, customerId} = req.body;

    // Validate input
    if (!amount || amount <= 0) {
      res.status(400).json({error: "Invalid amount"});
      return;
    }

    if (!paymentMethodId || !customerId) {
      res.status(400).json({
        error: "paymentMethodId and customerId are required",
      });
      return;
    }

    // Create and confirm payment intent with saved payment method
    // For saved methods, we can confirm directly on the backend
    // If 3D Secure is required, we'll handle it on the client
    const paymentIntent = await stripe.paymentIntents.create({
      amount: amount,
      currency: currency || "usd",
      customer: customerId,
      payment_method: paymentMethodId,
      confirmation_method: "automatic",
      confirm: true, // Try to confirm directly - no PaymentSheet needed!
      return_url: "syne://stripe-redirect", // For 3D Secure redirects if needed
    });

    // Return the client secret and status
    // If status is 'requires_action', client will handle 3D Secure
    res.json({
      clientSecret: paymentIntent.client_secret,
      status: paymentIntent.status,
      requiresAction: paymentIntent.status === "requires_action",
    });
  } catch (error) {
    console.error("Error creating payment intent with method:", error);
    res.status(500).json({
      error: error.message || "Failed to create payment intent",
    });
  }
});

/**
 * Process Order - Generate ZIP and CSV for print lab
 * This can be triggered when order status changes to processing
 *
 * TODO: Add AMS File Share upload when details are provided
 * NOTE: Temporarily commented out due to Eventarc permission setup
 * Uncomment after Eventarc permissions are propagated (wait 5-10 minutes)
 */
// exports.processOrder = onDocumentUpdated(
//     "orders/{orderId}",
//     async (event) => {
//       const newData = event.data.after.data();
//       const oldData = event.data.before.data();
//       const orderId = event.params.orderId;

//       // Only process when status changes to processing
//       if (
//         newData.status === "processing" &&
//           oldData.status !== "processing"
//       ) {
//         console.log(`Processing order: ${orderId}`);

//         // TODO: Implement ZIP/CSV generation and AMS upload
//         // For now, this is a placeholder
//         // The client-side PrintLabService handles ZIP/CSV generation
//         // This function can be used for AMS File Share upload
//         // when details are provided

//         return null;
//       }

//       return null;
//     });

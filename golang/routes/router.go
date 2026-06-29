package routes

import (
	"gin-backend/handlers"
	"gin-backend/middleware"
	"github.com/gin-gonic/gin"
)

func SetupRouter() *gin.Engine {
	r := gin.Default()

	r.Use(func(c *gin.Context) {
		c.Header("Access-Control-Allow-Origin", "*")
		c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
		c.Header("Access-Control-Allow-Headers", "Content-Type, Authorization")

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}
		c.Next()
	})

	authHandler := handlers.NewAuthHandler()
	productHandler := handlers.NewProductHandler()
	cartHandler := handlers.NewCartHandler()
	orderHandler := handlers.NewOrderHandler()
	otpHandler := handlers.NewOTPHandler()

	v1 := r.Group("/v1")
	{
		v1.GET("/health", func(c *gin.Context) {
			c.JSON(200, gin.H{"status": "ok", "service": "gin-firebase-backend"})
		})

		// Webhook server-to-server (tanpa auth user, pakai X-Webhook-Secret header)
		v1.POST("/webhook/payment-confirm", orderHandler.PaymentWebhook)

		auth := v1.Group("/auth")
		{
			auth.POST("/verify-token", authHandler.VerifyToken)
		}

		protected := v1.Group("")
		protected.Use(middleware.AuthMiddleware())
		{
			products := protected.Group("/products")
			{
				products.GET("", productHandler.GetAll)
				products.GET("/:id", productHandler.GetByID)

				adminProducts := products.Group("")
				adminProducts.Use(middleware.AdminOnly())
				{
					adminProducts.POST("", productHandler.Create)
					adminProducts.PUT("/:id", productHandler.Update)
					adminProducts.DELETE("/:id", productHandler.Delete)
				}
			}

			cart := protected.Group("/cart")
			{
				cart.GET("", cartHandler.GetCart)
				cart.POST("", cartHandler.AddToCart)
				cart.PUT("/:id", cartHandler.UpdateCartItem)
				cart.DELETE("/:id", cartHandler.RemoveCartItem)
				cart.DELETE("", cartHandler.ClearCart)
			}

			otp := protected.Group("/otp")
			{
				otp.POST("/send-email", otpHandler.SendEmail)
				otp.POST("/confirm", otpHandler.Confirm)
			}

			orders := protected.Group("/orders")
			{
				orders.POST("/checkout", orderHandler.Checkout)
				orders.GET("", orderHandler.GetMyOrders)
				orders.GET("/:id", orderHandler.GetOrderDetail)
				orders.POST("/:id/payment-confirm", orderHandler.ConfirmPayment)
			}
		}
	}

	return r
}

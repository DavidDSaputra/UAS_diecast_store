package models

import "gorm.io/gorm"

type Order struct {
	gorm.Model
	UserID           uint        `gorm:"not null;index" json:"user_id"`
	TotalAmount      float64     `gorm:"not null" json:"total_amount"`
	Status           string      `gorm:"size:30;default:pending;index" json:"status"`
	ShippingAddress  string      `gorm:"type:text;not null" json:"shipping_address"`
	Notes            string      `gorm:"type:text" json:"notes"`
	PaymentMethod    string      `gorm:"size:50;not null" json:"payment_method"`
	PaymentReference string      `gorm:"size:100" json:"payment_reference"`
	PaymentTxnID     string      `gorm:"size:100" json:"payment_transaction_id"`
	Items            []OrderItem `gorm:"foreignKey:OrderID" json:"items"`
}

type OrderItem struct {
	gorm.Model
	OrderID     uint    `gorm:"not null;index" json:"order_id"`
	ProductID   uint    `gorm:"not null" json:"product_id"`
	ProductName string  `gorm:"size:200;not null" json:"product_name"`
	Price       float64 `gorm:"not null" json:"price"`
	Quantity    int     `gorm:"not null" json:"quantity"`
	Subtotal    float64 `gorm:"not null" json:"subtotal"`
}

type CheckoutRequest struct {
	ShippingAddress string `json:"shipping_address" binding:"required,min=10"`
	Notes           string `json:"notes"`
	PaymentMethod   string `json:"payment_method" binding:"required"`
	OTPCode         string `json:"otp_code" binding:"required,len=6"`
	OTPType         string `json:"otp_type" binding:"required"`
}

type PaymentCallbackRequest struct {
	Status        string `json:"status" binding:"required"`
	Reference     string `json:"reference"`
	TransactionID string `json:"transaction_id"`
}

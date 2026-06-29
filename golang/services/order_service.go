package services

import (
	"errors"
	"fmt"
	"gin-backend/config"
	"gin-backend/models"
	"gin-backend/repositories"
	"math/rand"
	"time"

	"gorm.io/gorm"
)

type OrderService struct {
	orderRepo  *repositories.OrderRepository
	cartRepo   *repositories.CartRepository
	otpService *OTPService
}

func NewOrderService() *OrderService {
	return &OrderService{
		orderRepo:  repositories.NewOrderRepository(),
		cartRepo:   repositories.NewCartRepository(),
		otpService: NewOTPService(),
	}
}

func (s *OrderService) Checkout(userID uint, req *models.CheckoutRequest) (*models.Order, error) {
	if !isValidPaymentMethod(req.PaymentMethod) {
		return nil, errors.New("metode pembayaran tidak valid")
	}

	cartItems, err := s.cartRepo.FindByUser(userID)
	if err != nil {
		return nil, err
	}
	if len(cartItems) == 0 {
		return nil, errors.New("keranjang masih kosong")
	}

	totalAmount := 0.0
	for _, item := range cartItems {
		if item.Product.ID == 0 {
			return nil, errors.New("produk tidak ditemukan")
		}
		if item.Quantity > item.Product.Stock {
			return nil, fmt.Errorf("stok produk %s tidak mencukupi", item.Product.Name)
		}
		totalAmount += item.Product.Price * float64(item.Quantity)
	}
	if req.PaymentMethod != "global_institute_pay" {
		if err := s.otpService.Verify(userID, req.OTPCode, req.OTPType, "checkout"); err != nil {
			return nil, err
		}
	}

	order := &models.Order{
		UserID:           userID,
		TotalAmount:      totalAmount,
		Status:           "pending",
		ShippingAddress:  req.ShippingAddress,
		Notes:            req.Notes,
		PaymentMethod:    req.PaymentMethod,
		PaymentReference: generatePaymentReference(req.PaymentMethod),
	}

	err = config.DB.Transaction(func(tx *gorm.DB) error {
		if err := s.orderRepo.Create(tx, order); err != nil {
			return err
		}

		for _, cartItem := range cartItems {
			orderItem := &models.OrderItem{
				OrderID:     order.ID,
				ProductID:   cartItem.ProductID,
				ProductName: cartItem.Product.Name,
				Price:       cartItem.Product.Price,
				Quantity:    cartItem.Quantity,
				Subtotal:    cartItem.Product.Price * float64(cartItem.Quantity),
			}
			if err := s.orderRepo.CreateItem(tx, orderItem); err != nil {
				return err
			}

			product := cartItem.Product
			product.Stock -= cartItem.Quantity
			if err := tx.Save(&product).Error; err != nil {
				return err
			}
		}

		return tx.Where("user_id = ?", userID).Delete(&models.CartItem{}).Error
	})
	if err != nil {
		return nil, err
	}

	return s.orderRepo.FindByIDAndUser(order.ID, userID)
}

func isValidPaymentMethod(paymentMethod string) bool {
	switch paymentMethod {
	case "global_institute_pay", "bank_transfer", "virtual_account":
		return true
	default:
		return false
	}
}

func (s *OrderService) GetMyOrders(userID uint, page, limit int) ([]models.Order, int64, error) {
	if page <= 0 {
		page = 1
	}
	if limit <= 0 || limit > 100 {
		limit = 10
	}
	return s.orderRepo.FindAllByUser(userID, page, limit)
}

func (s *OrderService) GetOrderDetail(userID, orderID uint) (*models.Order, error) {
	return s.orderRepo.FindByIDAndUser(orderID, userID)
}

func (s *OrderService) ConfirmPayment(userID, orderID uint, req *models.PaymentCallbackRequest) (*models.Order, error) {
	order, err := s.orderRepo.FindByIDAndUser(orderID, userID)
	if err != nil {
		return nil, err
	}

	if order.PaymentMethod != "global_institute_pay" {
		return nil, errors.New("metode pembayaran order bukan Dompet Kampus")
	}
	if req.Status != "success" {
		return nil, errors.New("status pembayaran belum berhasil")
	}

	expectedInvoice := fmt.Sprintf("INV-%d", order.ID)
	if req.Reference != "" && req.Reference != order.PaymentReference && req.Reference != expectedInvoice {
		return nil, errors.New("referensi pembayaran tidak cocok")
	}

	if order.Status != "paid" {
		if err := s.orderRepo.UpdatePaymentResult(order, "paid", req.TransactionID); err != nil {
			return nil, err
		}
	}

	return s.orderRepo.FindByIDAndUser(orderID, userID)
}

// ConfirmPaymentWebhook confirms payment from a server-to-server webhook call.
// Unlike ConfirmPayment, this does not require a userID since the call comes from the e-wallet backend.
func (s *OrderService) ConfirmPaymentWebhook(orderID uint, reference, transactionID string) (*models.Order, error) {
	var order models.Order
	if err := config.DB.Where("id = ?", orderID).First(&order).Error; err != nil {
		return nil, errors.New("order tidak ditemukan")
	}

	if order.PaymentMethod != "global_institute_pay" {
		return nil, errors.New("bukan pembayaran Dompet Kampus")
	}

	expectedInvoice := fmt.Sprintf("INV-%d", order.ID)
	if reference != "" && reference != order.PaymentReference && reference != expectedInvoice {
		return nil, errors.New("referensi pembayaran tidak cocok")
	}

	if order.Status != "paid" {
		if err := s.orderRepo.UpdatePaymentResult(&order, "paid", transactionID); err != nil {
			return nil, err
		}
	}

	return s.orderRepo.FindByIDAndUser(order.ID, order.UserID)
}

func generatePaymentReference(paymentMethod string) string {
	prefix := "PAY"
	switch paymentMethod {
	case "global_institute_pay":
		prefix = "GIP"
	case "bank_transfer":
		prefix = "BANK"
	case "virtual_account":
		prefix = "VA"
	}

	randSource := rand.New(rand.NewSource(time.Now().UnixNano()))
	return fmt.Sprintf("%s-%d%04d", prefix, time.Now().Unix(), randSource.Intn(10000))
}

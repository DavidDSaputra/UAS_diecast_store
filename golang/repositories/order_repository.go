package repositories

import (
	"gin-backend/config"
	"gin-backend/models"
	"gorm.io/gorm"
)

type OrderRepository struct{}

func NewOrderRepository() *OrderRepository {
	return &OrderRepository{}
}

func (r *OrderRepository) Create(tx *gorm.DB, order *models.Order) error {
	return tx.Create(order).Error
}

func (r *OrderRepository) CreateItem(tx *gorm.DB, item *models.OrderItem) error {
	return tx.Create(item).Error
}

func (r *OrderRepository) FindAllByUser(userID uint, page, limit int) ([]models.Order, int64, error) {
	var orders []models.Order
	var total int64

	query := config.DB.Model(&models.Order{}).Where("user_id = ?", userID)
	query.Count(&total)

	offset := (page - 1) * limit
	result := query.
		Preload("Items").
		Order("created_at desc").
		Offset(offset).
		Limit(limit).
		Find(&orders)

	return orders, total, result.Error
}

func (r *OrderRepository) FindByIDAndUser(orderID, userID uint) (*models.Order, error) {
	var order models.Order
	result := config.DB.
		Preload("Items").
		Where("id = ? AND user_id = ?", orderID, userID).
		First(&order)
	return &order, result.Error
}

func (r *OrderRepository) UpdatePaymentResult(order *models.Order, status, transactionID string) error {
	return config.DB.Model(order).Updates(map[string]interface{}{
		"status":                 status,
		"payment_transaction_id": transactionID,
	}).Error
}

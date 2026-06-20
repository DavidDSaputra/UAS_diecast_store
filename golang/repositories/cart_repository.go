package repositories

import (
	"gin-backend/config"
	"gin-backend/models"
)

type CartRepository struct{}

func NewCartRepository() *CartRepository {
	return &CartRepository{}
}

func (r *CartRepository) FindByUser(userID uint) ([]models.CartItem, error) {
	var items []models.CartItem
	result := config.DB.
		Preload("Product").
		Where("user_id = ?", userID).
		Order("id desc").
		Find(&items)
	return items, result.Error
}

func (r *CartRepository) FindByIDAndUser(id, userID uint) (*models.CartItem, error) {
	var item models.CartItem
	result := config.DB.Preload("Product").Where("id = ? AND user_id = ?", id, userID).First(&item)
	return &item, result.Error
}

func (r *CartRepository) FindByUserAndProduct(userID, productID uint) (*models.CartItem, error) {
	var item models.CartItem
	result := config.DB.Preload("Product").Where("user_id = ? AND product_id = ?", userID, productID).First(&item)
	return &item, result.Error
}

func (r *CartRepository) Create(item *models.CartItem) error {
	return config.DB.Create(item).Error
}

func (r *CartRepository) Update(item *models.CartItem) error {
	return config.DB.Save(item).Error
}

func (r *CartRepository) Delete(item *models.CartItem) error {
	return config.DB.Delete(item).Error
}

func (r *CartRepository) ClearByUser(userID uint) error {
	return config.DB.Where("user_id = ?", userID).Delete(&models.CartItem{}).Error
}

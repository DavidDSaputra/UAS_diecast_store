package services

import (
	"errors"
	"gin-backend/models"
	"gin-backend/repositories"

	"gorm.io/gorm"
)

type CartService struct {
	cartRepo    *repositories.CartRepository
	productRepo *repositories.ProductRepository
}

func NewCartService() *CartService {
	return &CartService{
		cartRepo:    repositories.NewCartRepository(),
		productRepo: repositories.NewProductRepository(),
	}
}

func (s *CartService) GetCart(userID uint) (*models.CartResponse, error) {
	items, err := s.cartRepo.FindByUser(userID)
	if err != nil {
		return nil, err
	}

	responseItems := make([]models.CartItemResponse, 0, len(items))
	total := 0.0
	itemCount := 0

	for _, item := range items {
		subtotal := item.Product.Price * float64(item.Quantity)
		responseItems = append(responseItems, models.CartItemResponse{
			ID:        item.ID,
			ProductID: item.ProductID,
			Product:   item.Product,
			Quantity:  item.Quantity,
			Subtotal:  subtotal,
		})
		total += subtotal
		itemCount += item.Quantity
	}

	return &models.CartResponse{
		Items:     responseItems,
		Total:     total,
		ItemCount: itemCount,
	}, nil
}

func (s *CartService) AddToCart(userID, productID uint, quantity int) error {
	product, err := s.productRepo.FindByID(productID)
	if err != nil {
		return errors.New("produk tidak ditemukan")
	}
	if !product.IsActive {
		return errors.New("produk tidak aktif")
	}
	if product.Stock <= 0 {
		return errors.New("stok produk habis")
	}

	item, err := s.cartRepo.FindByUserAndProduct(userID, productID)
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return err
	}

	if err == nil {
		newQuantity := item.Quantity + quantity
		if newQuantity > product.Stock {
			return errors.New("jumlah melebihi stok produk")
		}
		item.Quantity = newQuantity
		return s.cartRepo.Update(item)
	}

	if quantity > product.Stock {
		return errors.New("jumlah melebihi stok produk")
	}

	return s.cartRepo.Create(&models.CartItem{
		UserID:    userID,
		ProductID: productID,
		Quantity:  quantity,
	})
}

func (s *CartService) UpdateCartItem(userID, cartItemID uint, quantity int) error {
	item, err := s.cartRepo.FindByIDAndUser(cartItemID, userID)
	if err != nil {
		return errors.New("item keranjang tidak ditemukan")
	}

	product, err := s.productRepo.FindByID(item.ProductID)
	if err != nil {
		return errors.New("produk tidak ditemukan")
	}
	if quantity > product.Stock {
		return errors.New("jumlah melebihi stok produk")
	}

	item.Quantity = quantity
	return s.cartRepo.Update(item)
}

func (s *CartService) RemoveCartItem(userID, cartItemID uint) error {
	item, err := s.cartRepo.FindByIDAndUser(cartItemID, userID)
	if err != nil {
		return errors.New("item keranjang tidak ditemukan")
	}
	return s.cartRepo.Delete(item)
}

func (s *CartService) ClearCart(userID uint) error {
	return s.cartRepo.ClearByUser(userID)
}

package repositories

import (
	"gin-backend/config"
	"gin-backend/models"
	"time"

	"gorm.io/gorm"
)

type OTPRepository struct{}

func NewOTPRepository() *OTPRepository {
	return &OTPRepository{}
}

func (r *OTPRepository) Create(code *models.OTPCode) error {
	return config.DB.Create(code).Error
}

func (r *OTPRepository) FindActive(userID uint, otpType, purpose string) (*models.OTPCode, error) {
	var code models.OTPCode
	err := config.DB.
		Where("user_id = ? AND type = ? AND purpose = ? AND used_at IS NULL AND expires_at > ?",
			userID, otpType, purpose, time.Now()).
		Order("created_at DESC").
		First(&code).Error
	if err != nil {
		return nil, err
	}
	return &code, nil
}

func (r *OTPRepository) MarkUsed(tx *gorm.DB, code *models.OTPCode) error {
	now := time.Now()
	return tx.Model(code).Update("used_at", now).Error
}

func (r *OTPRepository) ExpireActive(userID uint, otpType, purpose string) error {
	now := time.Now()
	return config.DB.Model(&models.OTPCode{}).
		Where("user_id = ? AND type = ? AND purpose = ? AND used_at IS NULL", userID, otpType, purpose).
		Update("used_at", now).Error
}

package models

import (
	"time"

	"gorm.io/gorm"
)

type OTPCode struct {
	gorm.Model
	UserID    uint       `gorm:"not null;index" json:"user_id"`
	Type      string     `gorm:"size:30;not null;index" json:"type"`
	Purpose   string     `gorm:"size:50;not null;index" json:"purpose"`
	CodeHash  string     `gorm:"size:128;not null" json:"-"`
	ExpiresAt time.Time  `gorm:"not null;index" json:"expires_at"`
	UsedAt    *time.Time `gorm:"index" json:"used_at,omitempty"`
}

type SendOTPRequest struct {
	Purpose string `json:"purpose"`
}

type ConfirmOTPRequest struct {
	Code    string `json:"code" binding:"required"`
	OTPType string `json:"otp_type" binding:"required"`
	Purpose string `json:"purpose"`
}

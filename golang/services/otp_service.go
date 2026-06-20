package services

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"fmt"
	"gin-backend/config"
	"gin-backend/models"
	"gin-backend/repositories"
	"os"
	"strconv"
	"strings"
	"time"

	"gorm.io/gorm"
)

type OTPService struct {
	otpRepo   *repositories.OTPRepository
	userRepo  *repositories.UserRepository
	emailSvc  *EmailService
	expiresIn int
}

func NewOTPService() *OTPService {
	expiresIn, _ := strconv.Atoi(os.Getenv("OTP_EXPIRY_MINUTES"))
	if expiresIn <= 0 {
		expiresIn = 5
	}

	return &OTPService{
		otpRepo:   repositories.NewOTPRepository(),
		userRepo:  repositories.NewUserRepository(),
		emailSvc:  NewEmailService(),
		expiresIn: expiresIn,
	}
}

func (s *OTPService) SendEmailOTP(userID uint, purpose string) (int, error) {
	purpose = normalizePurpose(purpose)

	user, err := s.userRepo.FindByID(userID)
	if err != nil {
		return 0, errors.New("user tidak ditemukan")
	}

	code, err := generateOTP()
	if err != nil {
		return 0, errors.New("gagal membuat OTP")
	}

	if err := s.otpRepo.ExpireActive(userID, "email", purpose); err != nil {
		return 0, err
	}

	otp := &models.OTPCode{
		UserID:    userID,
		Type:      "email",
		Purpose:   purpose,
		CodeHash:  hashOTP(userID, code),
		ExpiresAt: time.Now().Add(time.Duration(s.expiresIn) * time.Minute),
	}
	if err := s.otpRepo.Create(otp); err != nil {
		return 0, err
	}

	if err := s.emailSvc.SendOTP(user.Email, user.Name, code, s.expiresIn); err != nil {
		return 0, err
	}

	return s.expiresIn * 60, nil
}

func (s *OTPService) Verify(userID uint, code, otpType, purpose string) error {
	otpType = strings.ToLower(strings.TrimSpace(otpType))
	purpose = normalizePurpose(purpose)
	code = strings.TrimSpace(code)

	if otpType != "email" {
		return errors.New("otp_type harus 'email'")
	}
	if len(code) != 6 {
		return errors.New("kode OTP tidak valid")
	}

	otp, err := s.otpRepo.FindActive(userID, otpType, purpose)
	if err != nil {
		return errors.New("kode OTP tidak valid atau sudah kadaluarsa")
	}
	if otp.CodeHash != hashOTP(userID, code) {
		return errors.New("kode OTP tidak valid atau sudah kadaluarsa")
	}

	return config.DB.Transaction(func(tx *gorm.DB) error {
		return s.otpRepo.MarkUsed(tx, otp)
	})
}

func generateOTP() (string, error) {
	var bytes [4]byte
	if _, err := rand.Read(bytes[:]); err != nil {
		return "", err
	}

	value := int(bytes[0])<<24 | int(bytes[1])<<16 | int(bytes[2])<<8 | int(bytes[3])
	if value < 0 {
		value = -value
	}
	return fmt.Sprintf("%06d", value%1000000), nil
}

func hashOTP(userID uint, code string) string {
	secret := os.Getenv("JWT_SECRET")
	sum := sha256.Sum256([]byte(fmt.Sprintf("%s:%d:%s", secret, userID, code)))
	return hex.EncodeToString(sum[:])
}

func normalizePurpose(purpose string) string {
	purpose = strings.ToLower(strings.TrimSpace(purpose))
	if purpose == "" {
		return "checkout"
	}
	return purpose
}

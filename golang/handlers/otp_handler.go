package handlers

import (
	"net/http"

	"gin-backend/models"
	"gin-backend/services"
	"github.com/gin-gonic/gin"
)

type OTPHandler struct {
	otpService *services.OTPService
}

func NewOTPHandler() *OTPHandler {
	return &OTPHandler{otpService: services.NewOTPService()}
}

func (h *OTPHandler) SendEmail(c *gin.Context) {
	userID, err := getUserIDFromContext(c)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"success": false, "message": err.Error()})
		return
	}

	var req models.SendOTPRequest
	_ = c.ShouldBindJSON(&req)

	expiresIn, err := h.otpService.SendEmailOTP(userID, req.Purpose)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"success": false, "message": err.Error()})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "OTP berhasil dikirim ke email",
		"data": gin.H{
			"otp_type":   "email",
			"expires_in": expiresIn,
		},
	})
}

func (h *OTPHandler) Confirm(c *gin.Context) {
	userID, err := getUserIDFromContext(c)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"success": false, "message": err.Error()})
		return
	}

	var req models.ConfirmOTPRequest
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "message": err.Error()})
		return
	}

	if err := h.otpService.Verify(userID, req.Code, req.OTPType, req.Purpose); err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{
			"success":    false,
			"message":    err.Error(),
			"error_code": "INVALID_OTP",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{"success": true, "message": "OTP berhasil diverifikasi"})
}

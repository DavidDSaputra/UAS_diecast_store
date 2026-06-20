package services

import (
	"errors"
	"fmt"
	"net/smtp"
	"os"
	"strings"
)

type EmailService struct{}

func NewEmailService() *EmailService {
	return &EmailService{}
}

func (s *EmailService) SendOTP(to, name, code string, expiresMinutes int) error {
	host := os.Getenv("SMTP_HOST")
	port := os.Getenv("SMTP_PORT")
	user := os.Getenv("SMTP_USER")
	password := os.Getenv("SMTP_PASSWORD")
	from := os.Getenv("SMTP_FROM")
	fromName := os.Getenv("SMTP_FROM_NAME")

	if host == "" || port == "" || user == "" || password == "" || from == "" {
		return errors.New("SMTP belum dikonfigurasi")
	}
	if fromName == "" {
		fromName = "Diecast Store"
	}
	if strings.TrimSpace(name) == "" {
		name = "Collector"
	}

	auth := smtp.PlainAuth("", user, password, host)
	subject := "Kode OTP Checkout Diecast Store"
	body := fmt.Sprintf(
		"Halo %s,\r\n\r\nKode OTP checkout kamu adalah %s.\r\nKode ini berlaku selama %d menit.\r\n\r\nAbaikan email ini kalau kamu tidak sedang checkout.\r\n",
		name,
		code,
		expiresMinutes,
	)

	message := strings.Join([]string{
		fmt.Sprintf("From: %s <%s>", fromName, from),
		fmt.Sprintf("To: %s", to),
		fmt.Sprintf("Subject: %s", subject),
		"MIME-Version: 1.0",
		"Content-Type: text/plain; charset=UTF-8",
		"",
		body,
	}, "\r\n")

	return smtp.SendMail(host+":"+port, auth, from, []string{to}, []byte(message))
}

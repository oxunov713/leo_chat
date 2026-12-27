package httpx

import (
	"encoding/json"
	"net/http"
)

type Error struct {
	Error Detail `json:"error"`
}
type Detail struct {
	Code    string `json:"code"`
	Message string `json:"message"`
}

func ErrorBody(code, message string) Error { return Error{Error: Detail{Code: code, Message: message}} }

func WriteJSON(w http.ResponseWriter, status int, value any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(value)
}

package main

import (
	"net/http/httptest"
	"testing"
)

func TestRoutes(t *testing.T) {
	for _, tc := range []struct {
		method, path string
		code         int
	}{{"GET", "/readyz", 200}, {"POST", "/readyz", 405}, {"GET", "/other", 404}} {
		r := httptest.NewRecorder()
		handler().ServeHTTP(r, httptest.NewRequest(tc.method, tc.path, nil))
		if r.Code != tc.code || (tc.code == 200 && r.Body.String() != "ready\n") {
			t.Errorf("%s %s returned %d %q", tc.method, tc.path, r.Code, r.Body.String())
		}
	}
}

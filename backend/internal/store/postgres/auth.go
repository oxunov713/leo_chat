package postgres

import (
	"context"
	"errors"
	"regexp"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/leo-chat/backend/internal/auth"
)

type AuthRepository struct{ pool *pgxpool.Pool }

func NewAuthRepository(pool *pgxpool.Pool) *AuthRepository { return &AuthRepository{pool: pool} }

func (r *AuthRepository) CreateUser(ctx context.Context, user auth.User, email, passwordHash string) error {
	_, err := r.pool.Exec(ctx, `INSERT INTO users (id, email, password_hash, username, first_name, last_name, bio, created_at, updated_at)
		VALUES ($1, $2, $3, $4, $5, $6, '', $7, $7)`, user.ID, email, passwordHash, user.Username, user.FirstName, user.LastName, user.CreatedAt)
	return err
}

func (r *AuthRepository) FindUserByEmail(ctx context.Context, email string) (auth.User, string, error) {
	var user auth.User
	var hash string
	err := r.pool.QueryRow(ctx, `SELECT id, username, first_name, last_name, bio, created_at, COALESCE(password_hash, '') FROM users WHERE email = $1`, email).
		Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt, &hash)
	if errors.Is(err, pgx.ErrNoRows) {
		return auth.User{}, "", auth.ErrNotFound
	}
	if err != nil {
		return auth.User{}, "", err
	}
	return user, hash, nil
}

func (r *AuthRepository) FindUserByID(ctx context.Context, id string) (auth.User, error) {
	var user auth.User
	err := r.pool.QueryRow(ctx, `SELECT id, username, first_name, last_name, bio, created_at FROM users WHERE id = $1`, id).
		Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return auth.User{}, auth.ErrNotFound
	}
	if err != nil {
		return auth.User{}, err
	}
	return user, nil
}

func (r *AuthRepository) CreateRefreshSession(ctx context.Context, userID, sessionID string, hash []byte, expires time.Time, userAgent string) error {
	_, err := r.pool.Exec(ctx, `INSERT INTO refresh_sessions (id, user_id, token_hash, expires_at, user_agent) VALUES ($1, $2, $3, $4, $5)`, sessionID, userID, hash, expires, userAgent)
	return err
}

func (r *AuthRepository) RotateRefreshSession(ctx context.Context, oldHash []byte, newID string, newHash []byte, expires time.Time, userAgent string) (auth.User, error) {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return auth.User{}, err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	var userID string
	err = tx.QueryRow(ctx, `UPDATE refresh_sessions SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL AND expires_at > now() RETURNING user_id`, oldHash).Scan(&userID)
	if errors.Is(err, pgx.ErrNoRows) {
		return auth.User{}, auth.ErrInvalidToken
	}
	if err != nil {
		return auth.User{}, err
	}
	if _, err := tx.Exec(ctx, `INSERT INTO refresh_sessions (id, user_id, token_hash, expires_at, user_agent) VALUES ($1, $2, $3, $4, $5)`, newID, userID, newHash, expires, userAgent); err != nil {
		return auth.User{}, err
	}
	var user auth.User
	err = tx.QueryRow(ctx, `SELECT id, username, first_name, last_name, bio, created_at FROM users WHERE id = $1`, userID).
		Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
	if err != nil {
		return auth.User{}, err
	}
	if err := tx.Commit(ctx); err != nil {
		return auth.User{}, err
	}
	return user, nil
}

func (r *AuthRepository) RevokeRefreshSession(ctx context.Context, hash []byte) error {
	_, err := r.pool.Exec(ctx, `UPDATE refresh_sessions SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL`, hash)
	return err
}

func (r *AuthRepository) UpdateProfile(ctx context.Context, userID string, username, firstName, lastName, bio *string) (auth.User, error) {
	var user auth.User
	err := r.pool.QueryRow(ctx, `UPDATE users SET
		username = COALESCE($2, username),
		first_name = COALESCE($3, first_name),
		last_name = COALESCE($4, last_name),
		bio = COALESCE($5, bio),
		updated_at = now()
		WHERE id = $1
		RETURNING id, username, first_name, last_name, bio, created_at`, userID, username, firstName, lastName, bio).
		Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return auth.User{}, auth.ErrNotFound
	}
	if err != nil {
		return auth.User{}, err
	}
	return user, nil
}

var _ auth.Repository = (*AuthRepository)(nil)

func cleanUsername(s string) string {
	s = strings.ToLower(strings.TrimSpace(s))
	var b strings.Builder
	for _, c := range s {
		if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' {
			b.WriteRune(c)
		} else {
			b.WriteByte('_')
		}
	}
	return b.String()
}
func (r *AuthRepository) FindOrCreateProviderUser(ctx context.Context, provider, subject, email string, emailVerified bool, firstName, lastName, requestedUsername string) (auth.User, error) {
	tx, err := r.pool.Begin(ctx)
	if err != nil {
		return auth.User{}, err
	}
	defer func() { _ = tx.Rollback(ctx) }()
	var user auth.User
	err = tx.QueryRow(ctx, `SELECT u.id,u.username,u.first_name,u.last_name,u.bio,u.created_at FROM auth_identities i JOIN users u ON u.id=i.user_id WHERE i.provider=$1 AND i.provider_subject=$2`, provider, subject).Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
	if err == nil {
		if e := tx.Commit(ctx); e != nil {
			return auth.User{}, e
		}
		return user, nil
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return auth.User{}, err
	}
	verifiedEmail := ""
	if emailVerified {
		verifiedEmail = strings.ToLower(strings.TrimSpace(email))
	}
	if verifiedEmail != "" {
		err = tx.QueryRow(ctx, `SELECT id,username,first_name,last_name,bio,created_at FROM users WHERE email=$1 FOR UPDATE`, verifiedEmail).Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return auth.User{}, err
		}
	}
	if user.ID == "" {
		var id string
		if err = tx.QueryRow(ctx, `SELECT gen_random_uuid()::text`).Scan(&id); err != nil {
			return auth.User{}, err
		}
		base := cleanUsername(requestedUsername)
		if !regexp.MustCompile(`^[a-z0-9_]{3,32}$`).MatchString(base) {
			if at := strings.IndexByte(verifiedEmail, '@'); at > 0 {
				base = cleanUsername(verifiedEmail[:at])
			} else {
				base = "user"
			}
		}
		if len(base) < 3 {
			base = "user"
		}
		if len(base) > 24 {
			base = base[:24]
		}
		candidate := base
		for i := 0; i < 8; i++ {
			var taken bool
			if err = tx.QueryRow(ctx, `SELECT EXISTS(SELECT 1 FROM users WHERE username=$1)`, candidate).Scan(&taken); err != nil {
				return auth.User{}, err
			}
			if !taken {
				break
			}
			suffix := strings.ReplaceAll(id, "-", "")[:7]
			candidate = base + "_" + suffix
			if len(candidate) > 32 {
				candidate = candidate[:32]
			}
		}
		if firstName == "" {
			firstName = "User"
		}
		emailArg := any(nil)
		if verifiedEmail != "" {
			emailArg = verifiedEmail
		}
		err = tx.QueryRow(ctx, `INSERT INTO users(id,email,username,first_name,last_name) VALUES($1,$2,$3,$4,$5) RETURNING id,username,first_name,last_name,bio,created_at`, id, emailArg, candidate, firstName, lastName).Scan(&user.ID, &user.Username, &user.FirstName, &user.LastName, &user.Bio, &user.CreatedAt)
		if err != nil {
			return auth.User{}, err
		}
	}
	_, err = tx.Exec(ctx, `INSERT INTO auth_identities(id,user_id,provider,provider_subject,provider_email) VALUES(gen_random_uuid(),$1,$2,$3,$4)`, user.ID, provider, subject, email)
	if err != nil {
		return auth.User{}, err
	}
	if err = tx.Commit(ctx); err != nil {
		return auth.User{}, err
	}
	return user, nil
}

package com.dispatch.exception;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.validation.FieldError;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

import java.sql.SQLException;
import java.util.Map;
import java.util.stream.Collectors;

@RestControllerAdvice
public class GlobalExceptionHandler {

    public record ErrorDetail(String code, String message) {}

    public record ErrorEnvelope(ErrorDetail error) {}

    @ExceptionHandler(ApiException.class)
    public ResponseEntity<ErrorEnvelope> handleApiException(ApiException ex) {
        return ResponseEntity.status(ex.getStatus())
                .body(new ErrorEnvelope(new ErrorDetail(ex.getCode(), ex.getMessage())));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ErrorEnvelope> handleValidation(MethodArgumentNotValidException ex) {
        String details = ex.getBindingResult().getFieldErrors().stream()
                .map(FieldError::getDefaultMessage)
                .collect(Collectors.joining("; "));
        if (details.isBlank()) {
            details = "Validation failed";
        }
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(new ErrorEnvelope(new ErrorDetail("VALIDATION_ERROR", details)));
    }

    @ExceptionHandler({HttpMessageNotReadableException.class, MethodArgumentTypeMismatchException.class})
    public ResponseEntity<ErrorEnvelope> handleBadRequest(Exception ex) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(new ErrorEnvelope(new ErrorDetail("BAD_REQUEST", "Malformed request payload or parameter")));
    }

    @ExceptionHandler(DuplicateKeyException.class)
    public ResponseEntity<ErrorEnvelope> handleDuplicateKey(DuplicateKeyException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorEnvelope(new ErrorDetail("CONFLICT", "Resource already exists or violates uniqueness constraint")));
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<ErrorEnvelope> handleDataIntegrity(DataIntegrityViolationException ex) {
        Throwable cause = ex.getMostSpecificCause();
        if (cause instanceof SQLException sqlEx) {
            if ("45000".equals(sqlEx.getSQLState())) {
                return ResponseEntity.status(HttpStatus.CONFLICT)
                        .body(new ErrorEnvelope(new ErrorDetail("STATE_CONFLICT", sqlEx.getMessage())));
            }
            if (sqlEx.getErrorCode() == 1062) {
                return ResponseEntity.status(HttpStatus.CONFLICT)
                        .body(new ErrorEnvelope(new ErrorDetail("DUPLICATE_RESOURCE", "Duplicate entry violates uniqueness constraint")));
            }
        }
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(new ErrorEnvelope(new ErrorDetail("DATA_INTEGRITY_VIOLATION", "Database constraint violation")));
    }

    @ExceptionHandler(SQLException.class)
    public ResponseEntity<ErrorEnvelope> handleSqlException(SQLException ex) {
        if ("45000".equals(ex.getSQLState())) {
            return ResponseEntity.status(HttpStatus.CONFLICT)
                    .body(new ErrorEnvelope(new ErrorDetail("STATE_CONFLICT", ex.getMessage())));
        }
        if (ex.getErrorCode() == 1062) {
            return ResponseEntity.status(HttpStatus.CONFLICT)
                    .body(new ErrorEnvelope(new ErrorDetail("DUPLICATE_RESOURCE", "Duplicate entry violates uniqueness constraint")));
        }
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(new ErrorEnvelope(new ErrorDetail("DATABASE_ERROR", "A database error occurred")));
    }

    @ExceptionHandler(AuthenticationException.class)
    public ResponseEntity<ErrorEnvelope> handleAuthentication(AuthenticationException ex) {
        return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                .body(new ErrorEnvelope(new ErrorDetail("UNAUTHORIZED", "Authentication is required")));
    }

    @ExceptionHandler(AccessDeniedException.class)
    public ResponseEntity<ErrorEnvelope> handleAccessDenied(AccessDeniedException ex) {
        return ResponseEntity.status(HttpStatus.FORBIDDEN)
                .body(new ErrorEnvelope(new ErrorDetail("FORBIDDEN", "Insufficient permissions")));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<Map<String, Object>> handleUnexpected(Exception ex) {
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(Map.of("error", new ErrorDetail("INTERNAL_ERROR", "An unexpected internal error occurred")));
    }
}

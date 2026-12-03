package com.mybav.be.controller;

import com.mybav.be.service.DisplayLanguage;
import org.springframework.core.MethodParameter;
import org.springframework.http.MediaType;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.servlet.mvc.method.annotation.ResponseBodyAdvice;
import java.lang.reflect.Array;
import java.lang.reflect.RecordComponent;
import java.util.*;

/** Localizes display labels without changing API schemas or persisted values. */
@RestControllerAdvice(basePackages = "com.mybav.be.controller")
public class DisplayLanguageAdvice implements ResponseBodyAdvice<Object> {
    private static final Set<String> LABELS = Set.of("message", "label", "state", "termLabel");
    @Override public boolean supports(MethodParameter parameter, Class<? extends HttpMessageConverter<?>> converter) {
        return true;
    }
    @Override public Object beforeBodyWrite(Object body, MethodParameter parameter, MediaType mediaType,
            Class<? extends HttpMessageConverter<?>> converter, ServerHttpRequest request, ServerHttpResponse response) {
        if (!(MediaType.APPLICATION_JSON.isCompatibleWith(mediaType) || mediaType.getSubtype().endsWith("+json"))) return body;
        String language = DisplayLanguage.parse(request.getHeaders().getFirst("Accept-Language"));
        response.getHeaders().set("Content-Language", language);
        response.getHeaders().add("Vary", "Accept-Language");
        if (body == null || body instanceof String || !"en".equals(language)) return body;
        return localize(body, "");
    }
    private static Object localize(Object value, String key) {
        if (value == null) return null;
        if (value instanceof String text) return LABELS.contains(key) ? DisplayLanguage.message(text, true) : text;
        if (value instanceof Map<?, ?> source) {
            Map<Object,Object> output = new LinkedHashMap<>();
            source.forEach((k,v) -> output.put(k,localize(v,String.valueOf(k))));
            return output;
        }
        if (value instanceof Collection<?> source) return source.stream().map(v -> localize(v, "")).toList();
        if (value.getClass().isArray() && !value.getClass().getComponentType().isPrimitive()) {
            List<Object> output = new ArrayList<>();
            for (int i=0; i<Array.getLength(value); i++) output.add(localize(Array.get(value,i), ""));
            return output;
        }
        if (value.getClass().isRecord()) {
            Map<String,Object> output = new LinkedHashMap<>();
            try {
                for (RecordComponent field : value.getClass().getRecordComponents()) {
                    output.put(field.getName(),localize(field.getAccessor().invoke(value),field.getName()));
                }
                return output;
            } catch (ReflectiveOperationException ignored) { return value; }
        }
        // Keep dates, numbers, booleans and framework response objects intact.
        return value;
    }
}

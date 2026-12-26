import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import { getSeoMetaForPath } from '../data/seoRoutes';

function setMetaContent(selector, value) {
  if (!value) return;
  const el = document.querySelector(selector);
  if (el) {
    el.setAttribute('content', value);
  }
}

export default function PageSEO() {
  const location = useLocation();

  useEffect(() => {
    window.scrollTo({ top: 0, behavior: 'smooth' });

    const meta = getSeoMetaForPath(location.pathname);

    document.title = meta.title;
    setMetaContent('meta[name="title"]', meta.title);
    setMetaContent('meta[name="description"]', meta.description);
    setMetaContent('meta[name="keywords"]', meta.keywords);
    setMetaContent('meta[property="og:title"]', meta.title);
    setMetaContent('meta[property="og:description"]', meta.description);
    setMetaContent('meta[property="og:url"]', meta.canonicalUrl);
    setMetaContent('meta[name="twitter:title"]', meta.title);
    setMetaContent('meta[name="twitter:description"]', meta.description);
    setMetaContent('meta[name="twitter:url"]', meta.canonicalUrl);

    const robotsTag = document.querySelector('meta[name="robots"]');
    if (robotsTag) {
      robotsTag.setAttribute(
        'content',
        meta.noindex
          ? 'noindex, nofollow'
          : 'index, follow, max-snippet:-1, max-image-preview:large, max-video-preview:-1'
      );
    }

    const canonicalTag = document.querySelector('link[rel="canonical"]');
    if (canonicalTag) {
      canonicalTag.setAttribute('href', meta.canonicalUrl);
    }

    if (Array.isArray(meta.jsonLd) && meta.jsonLd.length > 0) {
      let jsonLdTag = document.getElementById('route-jsonld');
      if (!jsonLdTag) {
        jsonLdTag = document.createElement('script');
        jsonLdTag.id = 'route-jsonld';
        jsonLdTag.type = 'application/ld+json';
        document.head.appendChild(jsonLdTag);
      }
      jsonLdTag.textContent = JSON.stringify({
        '@context': 'https://schema.org',
        '@graph': meta.jsonLd.map(({ '@context': _ctx, ...rest }) => rest),
      });
    }
  }, [location.pathname]);

  return null;
}

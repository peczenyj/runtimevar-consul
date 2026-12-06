package consulvar

import (
	"context"
	"errors"
	"fmt"
	"net/url"
	"strconv"
	"sync"
	"time"

	"github.com/hashicorp/consul/api"
	"gocloud.dev/runtimevar"
)

// Scheme is the URL scheme consulvar registers its URLOpener under.
const Scheme = "consul"

// errInvalidQueryParameter reports a query parameter the opener does not know
// (or knows, but with an empty value).
var errInvalidQueryParameter = errors.New("invalid query parameter")

func init() {
	runtimevar.DefaultURLMux().RegisterVariable(Scheme, &URLOpener{})
}

// URLOpener opens Consul KV URLs like "consul://services/auth/db_url?decoder=string".
// See the package documentation for the supported query parameters.
type URLOpener struct {
	// Client, if set, is reused for every opened URL. When nil, each call builds
	// a client from api.DefaultConfig() (the standard Consul environment
	// variables). The Client is never closed by the returned Variable.
	Client *api.Client

	// Decoder is the fallback decoder used when the URL has no "decoder" query
	// parameter. When nil, runtimevar.BytesDecoder is used.
	Decoder *runtimevar.Decoder

	// Options holds defaults for fields not overridden by the URL.
	Options Options

	mu         sync.Mutex
	lazyClient *api.Client

	// opener is api.NewClient by default, but can be overridden in tests.
	opener func(*api.Config) (*api.Client, error)
}

// OpenVariableURL opens a runtimevar.Variable for the given Consul KV URL.
func (o *URLOpener) OpenVariableURL(ctx context.Context, u *url.URL) (*runtimevar.Variable, error) {
	q := u.Query()

	opts, err := o.parseOptions(ctx, u, q)
	if err != nil {
		return nil, err
	}

	key := keyFromURL(u)

	client, err := o.getOrCreateClient(u)
	if err != nil {
		return nil, err
	}

	return OpenVariable(client, key, opts)
}

func (o *URLOpener) parseOptions(ctx context.Context, u *url.URL, q url.Values) (*Options, error) {
	decoderName := q.Get("decoder")
	q.Del("decoder")

	decoder, err := runtimevar.DecoderByName(ctx, decoderName, o.decoderOrDefault())
	if err != nil {
		return nil, fmt.Errorf("open variable %q: %w", u, err)
	}

	opts := o.Options
	opts.Decoder = decoder

	takeString(q, "datacenter", &opts.Datacenter)
	takeString(q, "namespace", &opts.Namespace)
	takeString(q, "token", &opts.Token)

	if err := takeParsed(u, q, "allow_stale", strconv.ParseBool, &opts.AllowStale); err != nil {
		return nil, err
	}

	if err := takeParsed(u, q, "wait_time", time.ParseDuration, &opts.WaitTime); err != nil {
		return nil, err
	}

	if err := takeParsed(u, q, "require_consistent", strconv.ParseBool, &opts.RequireConsistent); err != nil {
		return nil, err
	}

	for param := range q {
		return nil, fmt.Errorf("open variable %q: %w %q", u, errInvalidQueryParameter, param)
	}

	return &opts, nil
}

// takeString moves the query parameter name into dst and removes it from q.
// An absent or empty parameter leaves dst (and q) untouched.
func takeString(q url.Values, name string, dst *string) {
	if v := q.Get(name); v != "" {
		*dst = v

		q.Del(name)
	}
}

// takeParsed is takeString for a parameter that parse must accept.
func takeParsed[T any](u *url.URL, q url.Values, name string, parse func(string) (T, error), dst *T) error {
	raw := q.Get(name)
	if raw == "" {
		return nil
	}

	v, err := parse(raw)
	if err != nil {
		return fmt.Errorf("open variable %q: invalid %s: %w", u, name, err)
	}

	*dst = v

	q.Del(name)

	return nil
}

func (o *URLOpener) getOrCreateClient(u *url.URL) (*api.Client, error) {
	if o.Client != nil {
		return o.Client, nil
	}

	o.mu.Lock()
	defer o.mu.Unlock()

	if o.lazyClient == nil {
		opener := o.opener
		if opener == nil {
			opener = api.NewClient
		}

		c, err := opener(api.DefaultConfig())
		if err != nil {
			return nil, fmt.Errorf("open variable %q: %w", u, err)
		}

		o.lazyClient = c
	}

	return o.lazyClient, nil
}

func (o *URLOpener) decoderOrDefault() *runtimevar.Decoder {
	if o.Decoder != nil {
		return o.Decoder
	}

	return runtimevar.BytesDecoder
}

// keyFromURL joins the URL host and path into a Consul KV key.
func keyFromURL(u *url.URL) string {
	return u.Host + u.Path
}
